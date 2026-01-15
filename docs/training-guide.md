# HEW Companion: field training guide

A half-day (4-hour) session for 10-20 Health Extension Workers and their supervisors at a health centre. Deliver it in the local language. Assume phones may have no data.

## Before the session
- Install the APK on every phone from USB or a shared SD card, so no data bundle is needed.
- Register each HEW on the server and print their device token as a QR code or a slip of paper.
- Sync each phone once on the health-centre Wi-Fi so the lessons are cached.
- Prepare 6 printed case cards: 2 red, 2 yellow and 2 green. Use real-looking scenarios with no patient names.

## Agenda
| Time | Activity | Method |
|---|---|---|
| 0:00 | Why the tool exists, and what it does **not** replace (the chart booklet, referral, supervisor) | Discussion |
| 0:20 | Settings: enter the token and choose a language | Everyone does it on their own phone |
| 0:35 | Counting breaths with the timer | Pairs. One breathes and one counts. Compare with a watch. |
| 1:00 | Assessing a child: walk through one case on a projector or a big phone | Demonstration |
| 1:30 | Case cards in pairs. Each pair classifies 3 cards and saves the visits. | Practice |
| 2:15 | Break | |
| 2:30 | Offline drill: airplane mode on, assess, save, then turn it off and sync. Watch the pending count go to 0. | Practice |
| 3:00 | Learn tab: complete one module and quiz | Individual |
| 3:30 | What to do when: the phone is lost, the app crashes, the result disagrees with your judgement (always refer when in doubt) | Discussion |
| 3:50 | Feedback form: what was confusing, missing words, wrong translations | Written or oral |

## Checking that it worked
- Every HEW classifies 3 of 3 case cards correctly by the end. Supervisors re-train anyone who doesn't.
- `GET /admin/training-progress` shows a quiz attempt for every participant after sync.
- Feedback is logged as issues, tagged `field-feedback`, and reviewed in the next sprint.

## Support after training
- One named contact per woreda for app problems, with a phone number on a sticker on each phone.
- Supervisors review the pending-sync count during monthly supportive-supervision visits.
