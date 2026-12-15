# HelpDesk legal pages (Notion setup)

Copy each `.md` file into a separate **Notion page**, publish it, then paste the public URLs into `Community/Utilities/Constants.swift` → `Constants.Legal`.

## Notion steps (about 15 minutes)

1. Create a free Notion account (or use your team workspace).
2. Create a top-level page called **HelpDesk Legal**.
3. Create three sub-pages:
   - Privacy Policy
   - Terms of Service
   - Community Guidelines
4. Paste the content from the matching `.md` file into each page.
5. Replace `[Month Day, 2026]` and `[State/Country]` placeholders.
6. For each page: **Share → Publish → Publish to web**.
7. Copy the public URL (looks like `https://your-name.notion.site/Privacy-Policy-...`).
8. Update `Constants.Legal` in the iOS project with those three URLs.

**Current published URLs (Notion):**
- Privacy: https://www.notion.so/helpdesklegal/Privacy-Policy-37a4a51de16880f39beaec63a13c776b
- Terms: https://www.notion.so/helpdesklegal/Terms-of-Service-37a4a51de168809d960dfffb5bf8412b
- Community Guidelines: https://www.notion.so/helpdesklegal/Community-Guidelines-37a4a51de16880468a71f72ac6cbfa70
9. Open each URL in Safari **in a private window** (not logged into Notion) to confirm it loads without login.

## App Store

Apple requires a working **Privacy Policy URL** in App Store Connect. Terms and Guidelines should match what users see in the app.

## Optional fourth page

Create a **Contact** page with support@helpdecks.com and link it from the website footer; the app already uses `mailto:support@helpdecks.com`.
