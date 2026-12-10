public with sharing class BookingTriggerHandler {
    public static void beforeSave(
        List<Booking__c> bookings,
        Map<Id, Booking__c> oldBookings
    ) {
        Set<Id> attendeeIds = new Set<Id>();
        Set<Id> eventIds = new Set<Id>();
        for (Booking__c booking : bookings) {
            Booking__c oldBooking = oldBookings == null ? null : oldBookings.get(booking.Id);
            if (oldBooking != null && !riskInputsChanged(booking, oldBooking)) {
                booking.Attendance_Risk_Score__c = oldBooking.Attendance_Risk_Score__c;
                booking.Risk_Level__c = oldBooking.Risk_Level__c;
                continue;
            }
            if (booking.Attendee__c != null) {
                attendeeIds.add(booking.Attendee__c);
            }
            if (booking.Event__c != null) {
                eventIds.add(booking.Event__c);
            }
        }

        Map<Id, Attendee__c> attendees = attendeeIds.isEmpty()
            ? new Map<Id, Attendee__c>()
            : new Map<Id, Attendee__c>([
                SELECT Id, Past_No_Shows_Count__c
                FROM Attendee__c
                WHERE Id IN :attendeeIds
            ]);
        Map<Id, Event__c> events = eventIds.isEmpty()
            ? new Map<Id, Event__c>()
            : new Map<Id, Event__c>([
                SELECT Id, Event_Date__c
                FROM Event__c
                WHERE Id IN :eventIds
            ]);

        for (Booking__c booking : bookings) {
            Booking__c oldBooking = oldBookings == null ? null : oldBookings.get(booking.Id);
            if (oldBooking != null && !riskInputsChanged(booking, oldBooking)) {
                continue;
            }
            booking.Attendance_Risk_Score__c = calculateRiskScore(
                attendees.get(booking.Attendee__c),
                events.get(booking.Event__c),
                booking.Reminder_Confirmed__c,
                booking.Booking_Status__c
            );
            booking.Risk_Level__c = getRiskLevel(booking.Attendance_Risk_Score__c);
        }
    }

    public static void afterSave(List<Booking__c> bookings, Map<Id, Booking__c> oldBookings) {
        Set<Id> eventIds = new Set<Id>();
        for (Booking__c booking : bookings) {
            Booking__c oldBooking = oldBookings == null ? null : oldBookings.get(booking.Id);
            if (oldBooking != null && !inventoryInputsChanged(booking, oldBooking)) {
                continue;
            }
            if (booking.Event__c != null) {
                eventIds.add(booking.Event__c);
            }
            if (oldBooking != null) {
                if (oldBooking.Event__c != null) {
                    eventIds.add(oldBooking.Event__c);
                }
            }
        }
        if (!eventIds.isEmpty()) {
            recalculateInventory(eventIds);
        }

        if (oldBookings == null) {
            return;
        }
        Set<String> promotedTiers = new Set<String>();
        for (Booking__c booking : bookings) {
            Booking__c oldBooking = oldBookings.get(booking.Id);
            if (oldBooking != null && oldBooking.Booking_Status__c == 'Confirmed' &&
                booking.Booking_Status__c == 'Cancelled' && booking.Event__c != null &&
                booking.Ticket_Type__c != null) {
                String key = String.valueOf(booking.Event__c) + ':' + String.valueOf(booking.Ticket_Type__c);
                if (!promotedTiers.contains(key)) {
                    WaitlistController.promoteNextForTier(booking.Event__c, booking.Ticket_Type__c);
                    promotedTiers.add(key);
                }
            }
        }
    }

    private static Boolean riskInputsChanged(Booking__c booking, Booking__c oldBooking) {
        return booking.Attendee__c != oldBooking.Attendee__c ||
            booking.Event__c != oldBooking.Event__c ||
            booking.Reminder_Confirmed__c != oldBooking.Reminder_Confirmed__c ||
            booking.Booking_Status__c != oldBooking.Booking_Status__c;
    }

    private static Boolean inventoryInputsChanged(Booking__c booking, Booking__c oldBooking) {
        return booking.Event__c != oldBooking.Event__c ||
            booking.Ticket_Type__c != oldBooking.Ticket_Type__c ||
            booking.Quantity__c != oldBooking.Quantity__c ||
            booking.Booking_Status__c != oldBooking.Booking_Status__c;
    }

    public static Decimal calculateRiskScore(
        Attendee__c attendee,
        Event__c eventRecord,
        Boolean reminderConfirmed,
        String bookingStatus
    ) {
        Decimal score = 0;
        if (attendee != null && attendee.Past_No_Shows_Count__c != null) {
            score += attendee.Past_No_Shows_Count__c * 30;
        }
        if (reminderConfirmed != true) {
            score += 20;
        }
        if (eventRecord != null && eventRecord.Event_Date__c != null) {
            Datetime nowValue = System.now();
            if (eventRecord.Event_Date__c >= nowValue &&
                eventRecord.Event_Date__c <= nowValue.addHours(24)) {
                score += 10;
            }
        }
        if (bookingStatus == 'Confirmed') {
            score -= 30;
        }
        return score;
    }

    public static String getRiskLevel(Decimal score) {
        Decimal riskScore = score == null ? 0 : score;
        if (riskScore <= 30) {
            return 'Low';
        }
        if (riskScore <= 60) {
            return 'Medium';
        }
        return 'High';
    }

    private static void recalculateInventory(Set<Id> eventIds) {
        if (eventIds.isEmpty()) {
            return;
        }
        Map<Id, Decimal> reservedByEvent = new Map<Id, Decimal>();
        Map<Id, Decimal> confirmedByEvent = new Map<Id, Decimal>();
        for (AggregateResult result : [
            SELECT Event__c eventId, SUM(Quantity__c) reservedQuantity
            FROM Booking__c
            WHERE Event__c IN :eventIds
                AND Booking_Status__c IN ('Pending', 'Confirmed')
            GROUP BY Event__c
        ]) {
            reservedByEvent.put((Id)result.get('eventId'), (Decimal)result.get('reservedQuantity'));
        }
        for (AggregateResult result : [
            SELECT Event__c eventId, SUM(Quantity__c) attendeeQuantity
            FROM Booking__c
            WHERE Event__c IN :eventIds
                AND Booking_Status__c = 'Confirmed'
            GROUP BY Event__c
        ]) {
            confirmedByEvent.put((Id)result.get('eventId'), (Decimal)result.get('attendeeQuantity'));
        }

        Map<Id, Decimal> reservedByTicketType = new Map<Id, Decimal>();
        for (AggregateResult result : [
            SELECT Ticket_Type__c ticketTypeId, SUM(Quantity__c) reservedQuantity
            FROM Booking__c
            WHERE Event__c IN :eventIds
                AND Ticket_Type__c != null
                AND Booking_Status__c IN ('Pending', 'Confirmed')
            GROUP BY Ticket_Type__c
        ]) {
            reservedByTicketType.put(
                (Id)result.get('ticketTypeId'),
                (Decimal)result.get('reservedQuantity')
            );
        }

        List<Event__c> eventsToUpdate = new List<Event__c>();
        for (Event__c eventRecord : [
            SELECT Id, Total_Capacity__c, Available_Tickets__c, Attendee_Count__c
            FROM Event__c
            WHERE Id IN :eventIds
        ]) {
            Decimal capacity = eventRecord.Total_Capacity__c == null ? 0 : eventRecord.Total_Capacity__c;
            Decimal available = remainingQuantity(capacity, reservedByEvent.get(eventRecord.Id));
            Decimal attendeeCount = confirmedByEvent.containsKey(eventRecord.Id)
                ? confirmedByEvent.get(eventRecord.Id)
                : 0;
            if (eventRecord.Available_Tickets__c != available ||
                eventRecord.Attendee_Count__c != attendeeCount) {
                eventsToUpdate.add(new Event__c(
                    Id = eventRecord.Id,
                    Available_Tickets__c = available,
                    Attendee_Count__c = attendeeCount
                ));
            }
        }
        if (!eventsToUpdate.isEmpty()) {
            update eventsToUpdate;
        }

        List<Ticket_Type__c> ticketTypesToUpdate = new List<Ticket_Type__c>();
        for (Ticket_Type__c ticketType : [
            SELECT Id, Total_Quantity__c, Available_Quantity__c
            FROM Ticket_Type__c
            WHERE Event__c IN :eventIds
        ]) {
            Decimal total = ticketType.Total_Quantity__c == null ? 0 : ticketType.Total_Quantity__c;
            Decimal available = remainingQuantity(total, reservedByTicketType.get(ticketType.Id));
            if (ticketType.Available_Quantity__c != available) {
                ticketTypesToUpdate.add(new Ticket_Type__c(
                    Id = ticketType.Id,
                    Available_Quantity__c = available
                ));
            }
        }
        if (!ticketTypesToUpdate.isEmpty()) {
            update ticketTypesToUpdate;
        }
    }

    private static Decimal remainingQuantity(Decimal total, Decimal reserved) {
        Decimal remaining = total - (reserved == null ? 0 : reserved);
        return remaining < 0 ? 0 : remaining;
    }
}
