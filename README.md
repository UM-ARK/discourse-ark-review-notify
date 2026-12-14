# discourse-ark-review-notify

Discourse 外掛：有內容進入 `/review` 時，為站務建立 Inbox 通知，並走原生 User API push（`HubPushNotificationPusher`）轉發給已授權的 App。

Discourse 核心的 `Jobs::NotifyReviewable` 只透過 MessageBus 更新網頁紅點，**不會**建立 `Notification`，因此也不會推到 ARK ALL。此外掛補上這一環。

## 安裝

在 Discourse 的 `app.yml` 外掛安裝清單加入 `git clone https://github.com/UM-ARK/discourse-ark-review-notify.git`，按標準流程重建。啟用前請確認接收端支援通知類型 1010。

## 行為

- 掛 `reviewable_created` 與重新進入 `pending` 的 `reviewable_transitioned_to`。
- 通知對象與核心審核計數相同：管理員；若該項目 `reviewable_by_moderator` 則含版主；開啟分類版主時含該分類審核組。不通知系統帳號與建立該審核項的人。
- 自訂通知類型 `ark_review_needed`，整數 **`1010`**（避開核心 1–45、follow 800–802、circles 900、live 1000）。
- 點 Inbox 項目進入 `/review/{id}`，不打開投稿正文。
- 審核通過／拒絕／忽略後，把對應未讀通知標為已讀。
- 不發 Discourse 郵件（`skip_send_email`），避免與既有審核電郵重複。
- User API push payload **不含** `topic_id`、excerpt、投稿正文，避免現有 ARK gateway 把待審核當成一般話題打開，也避免鎖屏洩漏。欄位只有 `notification_type`、`notification_id`、`reviewable_id`、`post_url`。

站點設定：`ark_review_notify_enabled`（預設開啟）。關掉後不再產生新通知。

## 權限與推送

發送前以核心 `Reviewable.viewable_by` 再限制收件人，套用分類、私信及目標帖子的可見權限。站內通知可能保存標題、用戶名稱及話題編號。權限日後變更不會自動清除既有通知。推送端須獨立支援類型 1010 及審核頁面路由。金鑰及允許的推送網址由站點管理員設定。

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
