# WegDamit

Personal Universal Mac app for preparing German Kleinanzeigen and Vinted listings. macOS 15 or later. Run `./build.sh` from this directory with Xcode and the cache environment in ~/.zshenv. Launch with `open build/WegDamit.app`. No package dependencies. The build is locally signed.

## First sale

1. Drag one item's image files from Finder or use New item. For iCloud photos, download them to the Mac first. Add notes about wear, tests, missing accessories and pickup. Click Research & write.
2. AI batch import sends thumbnails to the selected grouping provider. After review it prepares each listing with the providers chosen in Routing. Review the groups. Click a photo to inspect it or move it between drafts. The last photo can be copied to another draft, then the redundant draft can be deleted. Stop cancels pending work. Generate pending continues untitled drafts.
3. Answer questions in the notes and regenerate before making manual edits. Regeneration replaces both descriptions and title, retaining any asking price already set. Review all condition claims. Check pricing links and choose an amount. The private minimum guides replies only.
4. Export writes ordered, resized JPEG copies and Anzeigen.txt into a new folder. Upload the JPEGs yourself and copy the matching title, price and description. Mark the relevant marketplaces under Sale.
5. Paste a buyer message or use a cropped screenshot in Replies. Check the draft, copy and send manually. Save as sent keeps context. History is per item, so clear the conversation when switching buyers. The pin keeps the window on top.
6. Record the final price and marketplace. Remove active listings manually. Recent sold items inform subsequent estimates.

## Data and limits

The app stores plain JSON and photo copies under ~/Library/Application Support/WegDamit. Original files stay untouched. Back up the entire directory together. Do not run multiple instances against the same directory. The app is unsandboxed so it can start the selected command-line tools. It does not sign in to marketplaces or send messages.

The default provider uses Codex CLI with ChatGPT login, an ephemeral session, a temporary working directory and no API-key fallback. Tested with Codex CLI 0.174.0. Usage counts toward your account, including any account-level extra usage you have enabled. Listing generation sends resized images, notes and recent sale summaries to the listing provider. Combined Codex generation and research can search in the same request. Reply drafts use the screenshot or message, listing, private pricing rules and recent saved messages. Crop identifying details before sharing. Codex and Claude process their inputs remotely. The assistant can misread defects, prices, sales status and buyer intent. Check all outputs before use. Source links are model supplied and may expire.

Run `./check.sh` for offline checks. Optional `./check.sh --live` and `./check.sh --prices` use ChatGPT allowance with synthetic data.

## AI settings and publishing

Click AI settings at the bottom of the sidebar or press Command-comma. The picker reads visible image-capable entries in the local Codex model cache. Choose a specific model to adjust reasoning. Web research can be disabled for new drafts. Enter an asking price manually in that case.

The optional daily budget is a threshold checked before each inference call, including grouping and replies. It counts completed turns reported by this app only, summing input (including cached tokens) and output. It resets at local midnight. The last call may overshoot and interrupted calls may lack usage data. This does not measure your remaining ChatGPT plan allowance.

Follow Listing → Review price → Prepare to publish. The Publish tab keeps the fields, export, marketplace link and local tracking controls together. Each marketplace has its own listed status.

## Multiple photos and Codex detection

Drop multiple Finder images onto the window and choose Group & draft with AI, One item per photo, or Keep together. The second and third choices work offline. New item keeps selected photos together. AI batch import groups and drafts automatically. If grouping fails, open the saved draft and choose Listing → Split into items… to retry. Existing text and notes stay on the first group. Review them before publishing.

AI settings shows the detected Codex executable. Test checks the ChatGPT login without generating a response. If necessary, paste the absolute executable path printed by `which codex` on this Mac, or choose it manually. Clear the path to resume automatic detection. Finder launches can have a different PATH from Terminal. WegDamit also checks Homebrew, common user installations, Node version managers and the Codex app. For Codex tasks, sign in with ChatGPT on each Mac.

## Distribution

Run `./release.sh` for signed, notarized Universal builds. The script checks the extracted ZIP with codesign, stapler and Gatekeeper before placing it in `build/verified`. The usual `./build.sh` is only for local development. Use the WegDamit notarytool profile in the macOS login keychain. It uses the same App Store Connect key as HyperTower. If the key rotates, refresh the profile using `xcrun notarytool store-credentials WegDamit --keychain "$HOME/Library/Keychains/login.keychain-db"` and the current HyperTower signing setup for team 35SW4ET5AE. Keep credentials out of the repository.

To notarize an existing Developer ID signed build, run `./release.sh --archive /path/to/signed.zip`. For a signing-only test use `./release.sh --prepare`. Only distribute the verified ZIP.

## Background work in 1.2

While a provider runs, switch between items, edit text, review prices, or queue new imports and AI work. Jobs run one at a time and the status bar shows the queue. Stop all cancels the current job and clears waiting jobs. The queue is in memory only. Wait for queued imports to complete before quitting.

An incoming draft preserves changes made to titles, descriptions and prices. Changing notes during generation invalidates that result. Regenerate to include the new facts. Editing a conversation or listing during reply generation also discards the stale reply.

## Pause and review in 1.3

Pause waits for the current step to complete before the next request or queued job. Keep running withdraws a pending pause. Stop cancels work and clears any waiting jobs. If the last request finishes with nothing left to run, the queue simply finishes.

AI batch imports with multiple photos pause after grouping by default. Change this in AI settings or the drop dialog. Select a group in the bottom bar to edit notes, title or price. Click a photo to move it to another group or create a new group. Uncheck a group to keep its draft without generating it. Resume uses the current photos and notes. Turn on Pause between listings to review each result before continuing. Pauses and the queue last only while WegDamit stays open.

## Private sales in 1.4

The Listing and Publish copy buttons and the exported Anzeigen.txt include a fixed German private-sale clause for each nonempty description. It applies to existing drafts without changing stored text. Selecting only the editable body manually omits the footer. Previously published listings need to be updated separately. Disclose known defects accurately and check any custom legal text you added yourself.

## Bulk export in 1.6

Choose Export All in the sidebar, then all items, drafts only, unsold items or current search results. Choose a destination once. The new folder opens in Finder with one numbered subfolder per item. Each contains ordered JPEGs and Anzeigen.txt with the asking price and both marketplace descriptions. The export uses the current snapshot, including incomplete drafts. It does not wait for pending AI work or include private notes, minimum prices or conversations. Cancel removes the unfinished export.

## Providers in 1.7

Go to AI settings → Routing. Existing installations keep Codex until you select another provider. Changing the default resets the task overrides. Choose individual providers for grouping, replies and pricing after selecting your default. There is no automatic cloud fallback. Check these settings on each Mac. Model files, credentials and search services are separate from the signed app.

### Local processing

Open AI settings → Ollama → Setup instructions for copyable commands. Start Ollama and pull a vision model such as `qwen3.5:9b`. Refresh the list and choose a model. WegDamit connects to 127.0.0.1:11434 and rejects remote model entries. For fully offline operation use Ollama for every task and disable web search. The daily budget includes local input and output tokens even though local inference has no API charge.

For online pricing with local inference, start Docker Desktop or OrbStack, and follow the optional SearXNG instructions in the same panel. A local SearXNG installation with JSON output enabled also works. Set its loopback port if different from 18885. The setup command creates a Docker service named wegdamit-search, bound to localhost, that restarts with Docker. Stop it with `docker stop wegdamit-search`. The app sends product search terms to SearXNG, which sends them to search engines. The app does not directly download marketplace pages. Do not put personal information in product titles.

Local pricing uses Kleinanzeigen search snippets. The model picks comparable items, and the app checks prices against euro amounts in the snippets, drops duplicate matches and filters extreme outliers. The median requires at least two matches. Search snippets can be stale, truncated or misleading, especially for accessories, previous prices and shipping. Check linked listings before accepting a recommendation. If a separate pricing step fails, the German draft is retained. Correct the product title and use Pricing → Refresh prices to retry without rewriting the listing or changing its asking price.

### Claude Code

Install and sign in to the official Claude Code CLI yourself. Test the login under AI settings → Claude. Pick Haiku, Sonnet or Opus. The app runs the CLI in restricted mode with structured output and no persistent session. Native web pricing permits WebSearch. Optional SearXNG pricing sends the public snippets and product title to Claude for comparison instead. When a cloud provider is selected for pricing alone, it receives the title without the photos or seller notes. Verify the signed-in account before sending private data, especially with a Team subscription. Account limits and extra usage settings still apply.

For live checks with synthetic data use `./check.sh --live -provider Ollama -research NO`, `build/check --batch -provider Ollama -research NO`, and `build/check --market -provider Ollama`. Substitute Claude for Ollama to test Claude Code. The last check requires available offers and can fail when no suitable snippets are found.

WegDamit caches successful SearXNG results in memory for one hour per query. When upstream engines report failures with no results, new searches pause for five minutes. A saved draft can still be exported. A newly generated description or price may be inaccurate even when a model runs locally.
