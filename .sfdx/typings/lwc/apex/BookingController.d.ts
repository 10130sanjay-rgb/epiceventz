declare module "@salesforce/apex/BookingController.createBooking" {
  export default function createBooking(param: {eventId: any, attendeeId: any, ticketTypeId: any, quantity: any, promoCode: any, reminderConfirmed: any}): Promise<any>;
}
declare module "@salesforce/apex/BookingController.cancelBooking" {
  export default function cancelBooking(param: {bookingId: any}): Promise<any>;
}
