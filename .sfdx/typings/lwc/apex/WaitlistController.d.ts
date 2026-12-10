declare module "@salesforce/apex/WaitlistController.getEvents" {
  export default function getEvents(): Promise<any>;
}
declare module "@salesforce/apex/WaitlistController.getTicketTiers" {
  export default function getTicketTiers(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/WaitlistController.getQueue" {
  export default function getQueue(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/WaitlistController.addToWaitlist" {
  export default function addToWaitlist(param: {eventId: any, attendeeId: any, ticketTypeId: any}): Promise<any>;
}
declare module "@salesforce/apex/WaitlistController.acceptOffer" {
  export default function acceptOffer(param: {waitlistId: any}): Promise<any>;
}
declare module "@salesforce/apex/WaitlistController.expireOffer" {
  export default function expireOffer(param: {waitlistId: any}): Promise<any>;
}
