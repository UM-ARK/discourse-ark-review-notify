# discourse-ark-review-notify

Discourse 外掛：有內容進入 `/review` 時，為站務建立 Inbox 通知，並走原生 User API push（`HubPushNotificationPusher`）轉發給已授權的 App。

Discourse 核心的 `Jobs::NotifyReviewable` 只透過 MessageBus 更新網頁紅點，**不會**建立 `Notification`，因此也不會推到 ARK ALL。此外掛補上這一環。

```text
Documents/GitHub/
  harbor-local/                    # 本機 Docker 測試站
  discourse-ark-review-notify/     # 本外掛
  discourse-ark-push-badge/        # 既有推送只加角標，不產生新事件
```

## 行為

- 掛 `reviewable_created` 與重新進入 `pending` 的 `reviewable_transitioned_to`。
- 通知對象與核心審核計數相同：管理員；若該項目 `reviewable_by_moderator` 則含版主；開啟分類版主時含該分類審核組。不通知系統帳號與建立該審核項的人。
- 自訂通知類型 `ark_review_needed`，整數 **`1010`**（避開核心 1–45、follow 800–802、circles 900、live 1000）。
- 點 Inbox 項目進入 `/review/{id}`，不打開投稿正文。
- 審核通過／拒絕／忽略後，把對應未讀通知標為已讀。
- 不發 Discourse 郵件（`skip_send_email`），避免與既有審核電郵重複。
- User API push payload **不含** `topic_id`、excerpt、投稿正文，避免現有 ARK gateway 把待審核當成一般話題打開，也避免鎖屏洩漏。欄位只有 `notification_type`、`notification_id`、`reviewable_id`、`post_url`。

站點設定：`ark_review_notify_enabled`（預設開啟）。關掉後不再產生新通知。

## 公開發布

可以公開。倉庫不含金鑰、正式站主機名或私有 payload。正式站的 `push_api_secret_key`、`allowed_user_api_push_urls` 仍由 Discourse 管理端設定，本外掛不讀、不寫這些值。

正式站要讓 APP 顯示這類推送，**必須改 ARK 後端**：現有 `PUSH_HARBOR_ALLOWED_NOTIFICATION_TYPES` 不含 `1010`，gateway 會直接忽略。另需 App 導航 `harbor_review`。代碼尚未改，已記入：

- [harbor-local/docs/review-notify-production.md](../harbor-local/docs/review-notify-production.md)
- [UM-All-Backend/TODO_Optimize.md](../UM-All-Backend/TODO_Optimize.md)（「Harbor 審核隊列 `1010`」）
- [UM-All-Frontend/TODO_push.md](../UM-All-Frontend/TODO_push.md)（13.1.5）

**只裝此外掛時**：站務會在 Discourse／App Inbox 看到通知；ARK 尚未放行 `1010` 時，鎖屏推送不會送出。

## 本機測試

`harbor-local` 已可掛載本目錄。本機沙盒**沒有**正式 User API push URL，所以驗收以 Inbox 通知為準；`PostAlerter.push_notification` 在沒有 push client 時會直接返回。

```sh
# 在 harbor-local
make up
docker compose exec -T -u discourse forum bundle exec rails runner --skip-executor - \
  < ../discourse-ark-review-notify/script/local_verify.rb
```

也可手動：用 TL1 在「方舟百科」開新主題（會進審核），再用 `harbor_local_admin` 打開通知選單，應看到「待審核」。

後端 Ruby 變更後重啟 forum。JS 變更需讓 `start.sh` 偵測到檔案較新並 `assets:precompile`（刪 `tmp/.local-complete` 或改插件檔案後 `make up`）。

## 正式站

與 `discourse-ark-wiki` 相同，公開 Git 後加入 Discourse `app.yml` 的 `plugins:` 並重建容器。不要把本機 `HARBOR_LOCAL_ONLY` 腳本拿到正式站跑。建議先只驗 Inbox，再依 [正式站遷移清單](../harbor-local/docs/review-notify-production.md) 改 ARK 後端與 App。
