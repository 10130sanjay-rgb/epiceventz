declare module "@salesforce/apex/PaymentController.processPayment" {
  export default function processPayment(param: {bookingId: any, paymentMethod: any, simulateSuccess: any}): Promise<any>;
}
declare module "@salesforce/apex/PaymentController.cancelBooking" {
  export default function cancelBooking(param: {bookingId: any}): Promise<any>;
}
declare module "@salesforce/apex/PaymentController.refundPayment" {
  export default function refundPayment(param: {paymentId: any}): Promise<any>;
}
declare module "@salesforce/apex/PaymentController.getRevenueIntelligence" {
  export default function getRevenueIntelligence(param: {eventId: any}): Promise<any>;
}
