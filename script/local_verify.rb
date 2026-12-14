# frozen_string_literal: true

# docker compose exec -T -u discourse forum bundle exec rails runner --skip-executor - \
#   < ../discourse-ark-review-notify/script/local_verify.rb
abort "僅限本機" unless ENV["HARBOR_LOCAL_ONLY"] == "yes" &&
  Discourse.current_hostname == "localhost" && SiteSetting.disable_emails == "yes"

abort "外掛未啟用" unless SiteSetting.ark_review_notify_enabled
abort "通知類型未註冊" unless Notification.types[:ark_review_needed] == 1010

admin = User.find_by!(username: "harbor_local_admin", admin: true)
category = Category.find_by!(slug: "ark-encyclopedia")

ActiveRecord::Base.transaction do
  reviewable = ReviewableQueuedPost.needs_review!(
    created_by: Discourse.system_user,
    reviewable_by_moderator: true,
    payload: {
      "title" => "本機審核通知測試 #{SecureRandom.hex(4)}",
      "raw" => "這是本機審核通知測試，不應出現在鎖屏推送正文。",
      "category_id" => category.id,
    },
  )

  Jobs::ArkReviewNotify.new.execute(reviewable_id: reviewable.id)

  note = Notification.find_by!(
    user_id: admin.id,
    notification_type: DiscourseArkReviewNotify::NOTIFICATION_TYPE,
  )
  data = JSON.parse(note.data)
  raise "缺少 reviewable_id" unless data["reviewable_id"] == reviewable.id
  raise "不應寫入 raw" if note.data.include?("不應出現在鎖屏")
  raise "應為高優先" unless note.high_priority?

  payload = DiscourseArkReviewNotify::Notifier.new.send(:push_payload, reviewable, note)
  raise "push 不可含 topic_id" if payload.key?("topic_id")
  raise "push 路徑錯誤" unless payload["post_url"] == "/review/#{reviewable.id}"
  raise "push 類型錯誤" unless payload["notification_type"] == 1010

  DiscourseArkReviewNotify::Notifier.mark_read!(reviewable)
  raise "應標已讀" unless note.reload.read?

  puts "審核通知本機驗收通過 reviewable=#{reviewable.id} notification=#{note.id}"
  raise ActiveRecord::Rollback
end
