# Ridge · My day
Flutter 3.50.4 mobile follow-up app for one phone. Start with flutter pub get and flutter run. Android uses SDK 37 and Java 17 or newer. iOS requires macOS, Xcode, a signing team and a unique bundle ID. Run flutter test to check the planner, editor and navigation.

## Using Ridge
- Tap + to save a client, location, phone, optional roof area and latest activity. Use the microphone on a field for English or Malayalam dictation. Review or edit the text before accepting it. Availability depends on installed recognition services, language support, permissions and network. Speech may be processed by the device's recognition provider.
- Today shows due and overdue follow-ups. Pick a date by tapping the date or one of the five day buttons. Tap Today to return. Use the speaker to test the two-note alert.
- Open a follow-up to set the next activity and reminder. Expand the client header to change details. Call opens the dialler. The arrow on a site visit opens a map search for the saved location.
- Quotes lists open enquiries and previously measured records. Select a client, check the destination number, edit the area and rates, then preview. Save draft stores the latest values on this device. The reference is per enquiry. Jobs lists confirmed, roofing and completed entries. Mark done closes an enquiry. History is below the form.
- Android and iOS notification actions open the app to dial, move the next alert by four hours or close the record. System settings, privacy preferences, battery restrictions and Focus can change visibility, timing and sound. Lock-screen previews may expose names and locations. The system controls the look of notifications.
- There is one reminder per enquiry, with optional 24-hour repeats. The next 60 alerts across clients are queued on launch, resume and edits. Open regularly to replenish. A dismissed alert does not clear the overdue item.

## WhatsApp
Review the text and tap Open WhatsApp. This saves your inputs and passes the number and quotation text to WhatsApp via a wa.me link. A browser may appear first. Check the chat identity before pressing Send in WhatsApp. After returning, confirm only if you sent it. This records a snapshot in History and sets a 24-hour follow-up for an active sales enquiry. Existing job and closed statuses are retained. Cancelling leaves the original status and due time unchanged. No delivery or read receipts are available. The message is plain text with WhatsApp formatting, without a PDF. Copy message is available as a fallback. A ten-digit Indian mobile defaults to +91. Other countries require +country code.

## Device checks before use
Test with sample records. Allow notifications and use a custom date a few minutes ahead. Lock the phone, listen for both notes, test snoozing and confirm closure cancels future alerts. Repeat after an Android reboot. Check call, map, voice and permissions separately on both platforms.

Local preferences only. No shared backend, encrypted CRM database, automatic messaging or cloud backup. The voice feature transcribes individual fields and search text. It does not run arbitrary commands. Do not use this build as the only copy of real customer records.
