public with sharing class BookingController {
    @AuraEnabled
    public static Booking__c createBooking(
        Id eventId,
        Id attendeeId,
        Id ticketTypeId,
        Integer quantity,
        String promoCode,
        Boolean reminderConfirmed
    ) {
        if (eventId == null || attendeeId == null || ticketTypeId == null) {
            throw new AuraHandledException('Event, attendee, and ticket type are required.');
        }
        if (quantity == null || quantity <= 0 || quantity > 10000) {
            throw new AuraHandledException('Quantity must be between 1 and 10,000.');
        }

        List<Event__c> events = [
            SELECT Id, Status__c, Event_Date__c, Available_Tickets__c
            FROM Event__c
            WHERE Id = :eventId
            LIMIT 1
            FOR UPDATE
        ];
        if (events.isEmpty() || events[0].Status__c != 'Published') {
            throw new AuraHandledException('Bookings are only available for published events.');
        }
        Event__c eventRecord = events[0];

        List<Ticket_Type__c> ticketTypes = [
            SELECT Id, Event__c, Price__c, Available_Quantity__c, Is_Active__c
            FROM Ticket_Type__c
            WHERE Id = :ticketTypeId
            LIMIT 1
            FOR UPDATE
        ];
        if (ticketTypes.isEmpty() || ticketTypes[0].Event__c != eventId) {
            throw new AuraHandledException('The ticket type does not belong to this event.');
        }
        Ticket_Type__c ticketType = ticketTypes[0];
        if (ticketType.Is_Active__c == false) {
            throw new AuraHandledException('This ticket type is inactive and cannot be booked.');
        }

        List<Booking__c> existingBookings = [
            SELECT Id
            FROM Booking__c
            WHERE Event__c = :eventId
                AND Attendee__c = :attendeeId
                AND Booking_Status__c IN ('Pending', 'Confirmed')
            LIMIT 1
        ];
        if (!existingBookings.isEmpty()) {
            throw new AuraHandledException('This attendee already has an active booking for the event.');
        }
        if (eventRecord.Available_Tickets__c == null || eventRecord.Available_Tickets__c < quantity ||
            ticketType.Available_Quantity__c == null || ticketType.Available_Quantity__c < quantity) {
            throw new AuraHandledException('There are not enough tickets available.');
        }

        List<Attendee__c> attendees = [
            SELECT Id, Past_No_Shows_Count__c
            FROM Attendee__c
            WHERE Id = :attendeeId
            LIMIT 1
        ];
        if (attendees.isEmpty()) {
            throw new AuraHandledException('The attendee could not be found.');
        }

        Decimal unitPrice = ticketType.Price__c == null ? 0 : ticketType.Price__c;
        Decimal totalAmount = unitPrice * quantity;
        Decimal discountAmount = 0;
        if (promoCode != null && promoCode.trim().equalsIgnoreCase('EPIC10')) {
            discountAmount = (totalAmount * 0.10).setScale(2, RoundingMode.HALF_UP);
        }

        Booking__c booking = new Booking__c(
            Event__c = eventId,
            Attendee__c = attendeeId,
            Ticket_Type__c = ticketTypeId,
            Quantity__c = quantity,
            Booking_Reference__c = 'BK-' + EncodingUtil.convertToHex(Crypto.generateAesKey(128)),
            Promo_Code__c = String.isBlank(promoCode) ? null : promoCode.trim(),
            Discount_Amount__c = discountAmount,
            Total_Amount__c = totalAmount - discountAmount,
            Booking_Status__c = 'Pending',
            Reminder_Confirmed__c = reminderConfirmed == true
        );
        booking.Attendance_Risk_Score__c = BookingTriggerHandler.calculateRiskScore(
            attendees[0],
            eventRecord,
            booking.Reminder_Confirmed__c,
            booking.Booking_Status__c
        );
        booking.Risk_Level__c = BookingTriggerHandler.getRiskLevel(booking.Attendance_Risk_Score__c);
        insert booking;
        return booking;
    }

    @AuraEnabled
    public static Booking__c cancelBooking(Id bookingId) {
        if (bookingId == null) {
            throw new AuraHandledException('A booking is required.');
        }
        List<Booking__c> bookings = [
            SELECT Id, Booking_Status__c
            FROM Booking__c
            WHERE Id = :bookingId
            LIMIT 1
            FOR UPDATE
        ];
        if (bookings.isEmpty()) {
            throw new AuraHandledException('The booking could not be found.');
        }
        Booking__c booking = bookings[0];
        if (booking.Booking_Status__c == 'Cancelled') {
            throw new AuraHandledException('The booking is already cancelled.');
        }

        List<Payment__c> successfulPayments = [
            SELECT Id, Payment_Status__c
            FROM Payment__c
            WHERE Booking__c = :bookingId
                AND Payment_Status__c = 'Success'
            FOR UPDATE
        ];
        for (Payment__c payment : successfulPayments) {
            payment.Payment_Status__c = 'Refunded';
        }
        if (!successfulPayments.isEmpty()) {
            update successfulPayments;
        }

        booking.Booking_Status__c = 'Cancelled';
        update booking;
        return booking;
    }
}
