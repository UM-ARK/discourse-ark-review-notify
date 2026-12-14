# frozen_string_literal: true

module DiscourseArkReviewNotify
  class Notifier
    def self.notify!(reviewable_id)
      new.notify!(reviewable_id)
    end

    def self.mark_read!(reviewable)
      new.mark_read!(reviewable)
    end

    def notify!(reviewable_id)
      return unless SiteSetting.ark_review_notify_enabled

      reviewable = Reviewable.find_by(id: reviewable_id)
      return if reviewable.blank? || !reviewable.pending?

      recipient_ids(reviewable).each do |user_id|
        user = User.find_by(id: user_id)
        next if user.blank? || !user.active? || user.suspended?

        # 交由核心套用私信、分類及目標帖子的可見權限。
        next unless Reviewable.viewable_by(user, preload: false).exists?(id: reviewable.id)

        notify_user!(user, reviewable)
      end
    end

    def mark_read!(reviewable)
      return if reviewable.blank?

      scope = notifications_for(reviewable).where(read: false)
      return if scope.none?

      user_ids = scope.distinct.pluck(:user_id)
      scope.update_all(read: true)
      User.where(id: user_ids).find_each(&:publish_notifications_state)
    end

    private

    def notify_user!(user, reviewable)
      return if unread_exists?(user, reviewable)

      notification = Notification.create!(
        user: user,
        notification_type: NOTIFICATION_TYPE,
        high_priority: true,
        skip_send_email: true,
        topic_id: reviewable.topic_id,
        data: notification_data(reviewable).to_json,
      )

      PostAlerter.push_notification(user, push_payload(reviewable, notification))
    end

    def unread_exists?(user, reviewable)
      notifications_for(reviewable).where(user_id: user.id, read: false).exists?
    end

    def notifications_for(reviewable)
      Notification.where(notification_type: NOTIFICATION_TYPE).where(
        "data::jsonb ->> 'reviewable_id' = ?",
        reviewable.id.to_s,
      )
    end

    def recipient_ids(reviewable)
      ids = User.real.admins.pluck(:id)
      if reviewable.reviewable_by_moderator?
        ids.concat(User.real.moderators.pluck(:id))
      end
      if SiteSetting.enable_category_group_moderation? && reviewable.category_id.present?
        ids.concat(
          User
            .real
            .joins(:group_users)
            .joins(<<~SQL)
              INNER JOIN category_moderation_groups
                ON category_moderation_groups.group_id = group_users.group_id
            SQL
            .where("category_moderation_groups.category_id": reviewable.category_id)
            .pluck(:id),
        )
      end
      ids.uniq!
      ids.delete(reviewable.created_by_id)
      ids.delete(Discourse.system_user.id)
      ids
    end

    def notification_data(reviewable)
      {
        reviewable_id: reviewable.id,
        reviewable_type: reviewable.type.to_s,
        display_username: acting_username(reviewable),
        topic_title: topic_title(reviewable),
      }.compact
    end

    def push_payload(reviewable, notification)
      {
        "notification_type" => NOTIFICATION_TYPE,
        "notification_id" => notification.id,
        "reviewable_id" => reviewable.id,
        "post_url" => "/review/#{reviewable.id}",
      }
    end

    def acting_username(reviewable)
      reviewable.target_created_by&.username.presence ||
        reviewable.created_by&.username.presence
    end

    def topic_title(reviewable)
      title = reviewable.topic&.title
      return title if title.present?

      payload = reviewable.payload
      return unless payload.is_a?(Hash)

      payload["title"].presence || payload[:title].presence
    end
  end
end
