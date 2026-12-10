declare module "@salesforce/apex/EpicEventzOrganizerController.getOrganizerEvents" {
  export default function getOrganizerEvents(): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.getAllBookings" {
  export default function getAllBookings(): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.getAllTicketTypes" {
  export default function getAllTicketTypes(): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.saveTicketType" {
  export default function saveTicketType(param: {ticketType: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.getDashboardData" {
  export default function getDashboardData(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.getDashboardDataForAllEvents" {
  export default function getDashboardDataForAllEvents(): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.getFinancialDashboardData" {
  export default function getFinancialDashboardData(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.getWaitlistQueue" {
  export default function getWaitlistQueue(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.getCheckInSamples" {
  export default function getCheckInSamples(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.createEventAndTier" {
  export default function createEventAndTier(param: {eventName: any, venueId: any, category: any, eventDate: any, totalCapacity: any, basePrice: any, salesTarget: any, ticketTypeName: any, ticketPrice: any, ticketQuantity: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.getEventTicketTiers" {
  export default function getEventTicketTiers(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.saveEventWithTiers" {
  export default function saveEventWithTiers(param: {eventRecord: any, ticketTiers: any, deletedTierIds: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.updateEvent" {
  export default function updateEvent(param: {eventRecord: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.publishEvent" {
  export default function publishEvent(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.deleteEvent" {
  export default function deleteEvent(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.createExpense" {
  export default function createExpense(param: {eventId: any, expenseName: any, category: any, amount: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzOrganizerController.sendReminder" {
  export default function sendReminder(param: {bookingId: any}): Promise<any>;
}
