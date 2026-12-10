declare module "@salesforce/apex/CheckInController.checkIn" {
  export default function checkIn(param: {qrToken: any}): Promise<any>;
}
declare module "@salesforce/apex/CheckInController.getCheckInStats" {
  export default function getCheckInStats(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/CheckInController.getRecentCheckIns" {
  export default function getRecentCheckIns(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/CheckInController.answerSupportQuestion" {
  export default function answerSupportQuestion(param: {question: any}): Promise<any>;
}
declare module "@salesforce/apex/CheckInController.submitFeedback" {
  export default function submitFeedback(param: {eventId: any, attendeeId: any, rating: any, comments: any}): Promise<any>;
}
