import { apiInitializer } from "discourse/lib/api";
import { i18n } from "discourse-i18n";

export default apiInitializer((api) => {
  if (!api.container.lookup("service:site-settings").ark_review_notify_enabled) {
    return;
  }

  api.registerNotificationTypeRenderer(
    "ark_review_needed",
    (NotificationTypeBase) =>
      class extends NotificationTypeBase {
        get icon() {
          return "shield-halved";
        }

        get linkHref() {
          const id = this.notification?.data?.reviewable_id;
          return id ? `/review/${id}` : "/review";
        }

        get description() {
          return (
            this.notification?.data?.topic_title ||
            i18n("notifications.ark_review_needed")
          );
        }
      },
  );
});
