# Designing for low connectivity and low-end phones

Principles applied in the app, and the reasons for each.

1. **Local first, network second.** Every action, including assessing, saving and taking a lesson, works in airplane mode. The network is used only for syncing and the optional LLM explanation.
2. **Show sync state honestly.** The Visits tab shows how many records are waiting and a per-record cloud icon. HEWs need to trust that their data is safe on the phone.
3. **Retry-safe sync.** Records carry a UUID created on the device, so a sync cut off halfway can simply be pressed again.
4. **Small payloads.** Sync pulls only what changed since the last sync (`?since=`). Lessons are text and JSON, not video.
5. **Decision first, explanation second.** The result card leads with one instruction in colour: REFER URGENTLY, TREAT AT HEALTH POST or HOME CARE. Reasons and actions follow as short bullets.
6. **Reduce counting errors.** The built-in 60-second breath counter replaces watching a clock and counting in your head.
7. **Large targets and text.** 1.1x type scale, full-width buttons and checkbox rows for use outdoors and with one hand.
8. **Language.** Explanations are generated in Amharic, Afaan Oromo or Tigrinya. Field feedback on translations goes back into the prompt and the templates.
9. **Fail safe.** If the LLM is unavailable the app still gives a complete answer from the template. The disclaimer always tells the HEW to refer when in doubt.
