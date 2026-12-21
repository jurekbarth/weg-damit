<div align="center">
  <img src="docs/wegdamit.png" width="104" alt="">
  <h1>WegDamit</h1>
  <p><strong>Turn a camera roll full of stuff into German listings for Kleinanzeigen and Vinted.</strong></p>
  <p>A Mac app for sorting photos, finding an asking price and answering “Was letzte Preis?”</p>
  <p><a href="https://github.com/jurekbarth/weg-damit/releases/download/v1.7/WegDamit-1.7-macOS.zip"><strong>Download WegDamit 1.7 for Mac ↓</strong></a> &nbsp; · &nbsp; <a href="#get-started">Get started</a> &nbsp; · &nbsp; <a href="#choose-your-ai">Choose your AI</a></p>
  <p><sub>macOS 15+ &nbsp; · &nbsp; Apple silicon &amp; Intel &nbsp; · &nbsp; Signed &amp; notarized</sub></p>
</div>

## The photos are done. Why is everything still in the hallway?

You took 40 photos on Sunday. Now you have to remember which charger goes with which device, check what other people are asking, describe every scratch and write it all over again for a second marketplace.

**Drop the whole batch into WegDamit.** It groups the photos by item and pauses so you can fix a mix-up or add a detail only you know. Then it drafts a separate German description for each marketplace while you review the first item.

### A few words are enough

Imagine selling a pair of headphones. Drop in the photos and jot down what the pictures can’t tell you.

| | Example |
|---|---|
| **Your notes** | Sony WH-1000XM4, Kratzer links, kein Kabel, Akku nicht getestet |
| **Kleinanzeigen draft** | Ich verkaufe meine Sony WH-1000XM4. Die linke Hörmuschel hat einen Kratzer. Zur Akkulaufzeit kann ich nichts sagen, da ich sie nicht getestet habe. Ein Kabel ist nicht dabei. |
| **Vinted draft** | Sony WH-1000XM4 mit einem Kratzer an der linken Hörmuschel. Ohne Kabel. Akku nicht getestet. |
| **Buyer** | Wie lange hält der Akku noch? |
| **Suggested reply** | Hi! Die Akkulaufzeit habe ich nicht getestet, deshalb kann ich dir leider keine genaue Dauer nennen. |

WegDamit asks about missing details and flags possible defects for review. When you use **Copy** or **Export**, it adds a short German private-sale clause to each description.

## From “What’s it worth?” to “Sold”

- **Pick a price you can explain.** Review comparable offers, open the sources and set your asking price. Refresh prices later without losing your edits. Active offers show asking prices. Final sale prices can differ.
- **Keep your minimum to yourself.** Set a private floor, then paste a message or use a cropped screenshot. WegDamit drafts a German reply with your negotiating limits in mind. You decide what to send.
- **Prepare a whole clear-out in one go.** Export all unsold items or just the ones you’ve filtered for. Each gets a folder of ordered, resized JPEGs and an `Anzeigen.txt` with the price and both descriptions. Your originals stay untouched.
- **Know what’s still for sale.** Track Kleinanzeigen and Vinted separately. Record the final price and where the item sold so your own sales can inform future estimates.

You publish, message buyers and take listings down yourself. WegDamit doesn’t need your marketplace passwords.

## Get started

1. **[Download the signed Mac app](https://github.com/jurekbarth/weg-damit/releases/download/v1.7/WegDamit-1.7-macOS.zip)**, unzip it and move WegDamit to Applications.
2. **Choose a provider** in **AI settings → Routing** (⌘,). Use an existing Codex or Claude Code login, or set up Ollama locally. The provider tools and models are installed separately.
3. **Drop photos from Finder.** Choose **Keep together** for one item, **One item per photo** for individual shots or **Group & draft with AI** for a mixed batch. Download iCloud originals to your Mac first.
4. **Review and publish.** Add notes about wear, missing parts or pickup. For a single item, click **Research & write**. Check the facts and prices, then use **Prepare to publish** to copy the text, export photos and open the marketplace.

## Choose your AI

| If you want to… | Choose | Setup |
|---|---|---|
| Keep photos and drafts on your Mac | **Ollama** | Open **AI settings → Ollama → Setup instructions**. Start Ollama, pull a vision model such as `qwen3.5:9b`, then refresh the model list. |
| Use your ChatGPT account | **Codex** (default) | Install the Codex CLI, sign in with ChatGPT and click **Test** under **AI settings → Codex**. |
| Use your Claude account | **Claude Code** | Install and sign in to the Claude Code CLI. Test the login under **AI settings → Claude** and select Haiku, Sonnet or Opus. |

**Mix and match by task.** For example, use Ollama for photos, descriptions and replies, then use Codex for pricing alone. In that setup, only the product title goes to Codex. For fully offline use, select Ollama for every task, disable web research and enter your own price.

Set the default first. Changing it resets the overrides for grouping, pricing and replies. WegDamit never switches to a cloud provider automatically. Check your settings on each Mac.

## Tips and troubleshooting

<details>
<summary><strong>Review a batch, fix photo groups or pause work</strong></summary>

AI batch import sends thumbnails to the grouping provider and pauses after grouping by default. Change this in AI settings or the drop dialog. Select a group in the bottom bar to edit its notes, title or price. Click a photo to inspect it, move it or create another group. If it’s the last photo, copy it to another group and delete the redundant draft. Uncheck a group to keep it without generating text.

**Resume** uses the current photos and notes. Enable **Pause between listings** to check each result. If several items ended up in one draft, use **Listing → Split into items…**. Existing text and notes stay with the first group. **Generate pending** continues untitled drafts.

Jobs run one at a time in the background. **Pause** takes effect after the current step. **Keep running** withdraws a pending pause. **Stop all** cancels the current job and clears the queue. Wait for imports to finish before quitting because the queue and pauses live only in memory.

</details>

<details>
<summary><strong>Edit a listing, export a batch or manage buyer conversations</strong></summary>

Answer questions in the notes before regenerating. Regeneration replaces the title and descriptions but keeps an existing asking price. Edits made while a draft is running are preserved. Changing notes invalidates the incoming draft. Editing a conversation or listing during reply generation discards the stale reply.

Use the Listing or Publish copy buttons to include the private-sale clause. Manually selecting just the editable text omits it. Check any custom wording and disclose known defects accurately. Already published listings need to be updated separately.

**Export All** supports all items, drafts, unsold items or current search results. The export captures the current state, including incomplete drafts, without waiting for queued jobs. It excludes private notes, minimum prices and conversations. Cancelling removes the unfinished export.

In **Replies**, pin the window above the marketplace and use **Save as sent** to keep context. History is per item, so clear the conversation when switching buyers.

</details>

<details>
<summary><strong>Research prices with Ollama and SearXNG</strong></summary>

For online research with local inference, start Docker Desktop or OrbStack and follow the optional SearXNG instructions under **AI settings → Ollama**. The setup creates a local service named `wegdamit-search` that restarts with Docker. Stop it with `docker stop wegdamit-search`. An existing local SearXNG installation with JSON output enabled also works. Adjust the loopback port if it differs from `18885`.

SearXNG forwards product queries to search engines. Keep personal details out of titles. WegDamit uses Kleinanzeigen search snippets without directly downloading marketplace pages. The model selects comparable offers. WegDamit checks euro amounts, removes duplicates and filters extreme outliers. It needs at least two matches to calculate a median.

Check the links for accessories, shipping costs, old prices and stale offers. Results are cached in memory for an hour per query. When search engines report failures with no results, searches pause for five minutes. If a separate pricing step fails, your draft stays available. Correct the title and use **Pricing → Refresh prices** to retry without rewriting the listing or changing your asking price.

</details>

<details>
<summary><strong>Find Codex, check provider access and manage usage</strong></summary>

Finder and Terminal can use different executable paths. If Codex isn’t detected, run `which codex` in Terminal and paste the absolute path into AI settings. Clear it to resume automatic detection. **Test** checks your ChatGPT login without generating a response. Select a specific image-capable model from the local Codex cache to adjust reasoning.

Codex uses an ephemeral session in a temporary directory with no API-key fallback. Claude Code runs in restricted mode with structured output and no persistent session. Native Claude pricing permits WebSearch. Optional SearXNG pricing sends the title and public search snippets to Claude.

The optional daily token budget checks usage before each request and resets at local midnight. It counts reported input, cached tokens and output from completed WegDamit calls, including local inference. A final request may exceed the threshold and interrupted calls may report no usage. Your provider’s plan limits and extra usage settings still apply.

</details>

## Privacy and storage

Ollama connects to `127.0.0.1:11434` and rejects remote model entries. Codex and Claude process data remotely. Check which account is signed in, especially on a work Mac.

- **Listing generation** can share resized photos, notes and recent sale summaries with the selected provider. Codex can combine drafting and web research in one request.
- **Replies** can share the message or screenshot, listing, private notes, price floor and recent conversation with the reply provider. Crop identifying details first. Review every draft for mistakes or private information before sharing it.
- **Local storage** includes plain JSON and photo copies in `~/Library/Application Support/WegDamit`. Back up the entire folder and use only one app instance at a time. WegDamit runs unsandboxed so it can start the selected command-line tools.

## Development

<details>
<summary><strong>Build and test from source</strong></summary>

Install Xcode and configure `XDG_CACHE_HOME` in `~/.zshenv`. The development build targets Apple silicon and uses local signing. No package dependencies are required.

```sh
./build.sh
open build/WegDamit.app
./check.sh
```

The default checks run offline. Optional live checks use synthetic data and may consume provider allowance. Use `./check.sh --live` or `./check.sh --prices` for Codex. For Ollama, run the following commands. Substitute `Claude` to test Claude Code. The market check requires suitable live offers.

```sh
./check.sh --live -provider Ollama -research NO
build/check --batch -provider Ollama -research NO
build/check --market -provider Ollama
```

</details>

<details>
<summary><strong>Sign and notarize a Universal release</strong></summary>

Run `./release.sh` with the WegDamit notarytool profile in the macOS login keychain. The script signs the Universal app with Developer ID, notarizes it, staples the ticket and checks the extracted ZIP with codesign, stapler and Gatekeeper. Distribute only the verified ZIP in `build/verified`.

To notarize an existing Developer ID signed build, run `./release.sh --archive /path/to/signed.zip`. For a signing-only test use `./release.sh --prepare`. If the signing key rotates, refresh the WegDamit profile using the current HyperTower setup for team 35SW4ET5AE and `xcrun notarytool store-credentials WegDamit --keychain "$HOME/Library/Keychains/login.keychain-db"`. Keep credentials out of the repository.

</details>
