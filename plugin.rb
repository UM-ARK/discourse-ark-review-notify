# frozen_string_literal: true

# name: discourse-ark-review-notify
# about: Notify staff when a review queue item needs attention, including User API push.
# version: 0.1.0
# authors: UM-ARK
# url: https://github.com/UM-ARK/discourse-ark-review-notify
# required_version: 3.2.0

enabled_site_setting :ark_review_notify_enabled

register_svg_icon "shield-halved"

module ::DiscourseArkReviewNotify
  PLUGIN_NAME = "discourse-ark-review-notify"
  # Keep this integer stable. Core uses 1–45, follow 800–802, circles 900,
  # and Discourse's live plugin uses 1000.
  NOTIFICATION_TYPE = 1010
  NOTIFICATION_TYPE_NAME = :ark_review_needed
end

require_relative "lib/discourse_ark_review_notify"

after_initialize do
  Notification.types[DiscourseArkReviewNotify::NOTIFICATION_TYPE_NAME] =
    DiscourseArkReviewNotify::NOTIFICATION_TYPE

  require_relative "app/jobs/regular/ark_review_notify"
  require_relative "lib/discourse_ark_review_notify/notifier"

  on(:reviewable_created) do |reviewable|
    next unless SiteSetting.ark_review_notify_enabled
    next unless reviewable.pending?

    Jobs.enqueue(:ark_review_notify, reviewable_id: reviewable.id)
  end

  on(:reviewable_transitioned_to) do |status, reviewable|
    next unless SiteSetting.ark_review_notify_enabled

    if status.to_s == "pending"
      Jobs.enqueue(:ark_review_notify, reviewable_id: reviewable.id)
    else
      DiscourseArkReviewNotify::Notifier.mark_read!(reviewable)
    end
  end
end
