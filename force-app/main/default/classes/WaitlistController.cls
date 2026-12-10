public with sharing class WaitlistController {
    @AuraEnabled(cacheable=true)
    public static List<Event__c> getEvents() {
        return [
            SELECT Id, Name
            FROM Event__c
            ORDER BY Name
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Ticket_Type__c> getTicketTiers(Id eventId) {
        if (eventId == null) {
            return [
                SELECT Id, Name, Event__c, Event__r.Name, Total_Quantity__c,
                    Available_Quantity__c
                FROM Ticket_Type__c
                ORDER BY Available_Quantity__c ASC NULLS LAST
            ];
        }
        return [
            SELECT Id, Name, Event__c, Event__r.Name, Total_Quantity__c,
                Available_Quantity__c
            FROM Ticket_Type__c
            WHERE Event__c = :eventId
            ORDER BY Available_Quantity__c ASC NULLS LAST
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Waitlist__c> getQueue(Id eventId) {
        if (eventId == null) {
            return [
                SELECT Id, Event__c, Event__r.Name, Attendee__c, Attendee__r.Name,
                    Attendee__r.Email__c, Ticket_Type__c, Ticket_Type__r.Name,
                    Queue_Position__c, Status__c, Offer_Expiry__c, CreatedDate
                FROM Waitlist__c
                ORDER BY Ticket_Type__r.Name, Queue_Position__c ASC NULLS LAST
            ];
        }
        return [
            SELECT Id, Event__c, Event__r.Name, Attendee__c, Attendee__r.Name,
                Attendee__r.Email__c, Ticket_Type__c, Ticket_Type__r.Name,
                Queue_Position__c, Status__c, Offer_Expiry__c, CreatedDate
            FROM Waitlist__c
            WHERE Event__c = :eventId
            ORDER BY Ticket_Type__r.Name, Queue_Position__c ASC NULLS LAST
        ];
    }

    @AuraEnabled
    public static Waitlist__c addToWaitlist(Id eventId, Id attendeeId, Id ticketTypeId) {
        if (eventId == null || attendeeId == null || ticketTypeId == null) {
            throw new AuraHandledException('Event, attendee, and ticket type are required.');
        }
        List<Ticket_Type__c> ticketTypes = [
            SELECT Id, Event__c, Available_Quantity__c
            FROM Ticket_Type__c
            WHERE Id = :ticketTypeId
            LIMIT 1
            FOR UPDATE
        ];
        if (ticketTypes.isEmpty() || ticketTypes[0].Event__c != eventId) {
            throw new AuraHandledException('The ticket type does not belong to this event.');
        }
        if (ticketTypes[0].Available_Quantity__c == null ||
            ticketTypes[0].Available_Quantity__c > 0) {
            throw new AuraHandledException('This ticket type is not sold out.');
        }

        List<Waitlist__c> existingEntries = [
            SELECT Id
            FROM Waitlist__c
            WHERE Event__c = :eventId
                AND Attendee__c = :attendeeId
                AND Ticket_Type__c = :ticketTypeId
                AND Status__c IN ('Waiting', 'Offered')
            LIMIT 1
        ];
        if (!existingEntries.isEmpty()) {
            throw new AuraHandledException('The attendee is already on this ticket type waitlist.');
        }

        List<Waitlist__c> lastEntries = [
            SELECT Queue_Position__c
            FROM Waitlist__c
            WHERE Ticket_Type__c = :ticketTypeId
            ORDER BY Queue_Position__c DESC NULLS LAST
            LIMIT 1
        ];
        Decimal nextPosition = lastEntries.isEmpty() || lastEntries[0].Queue_Position__c == null
            ? 1
            : lastEntries[0].Queue_Position__c + 1;
        Waitlist__c entry = new Waitlist__c(
            Event__c = eventId,
            Attendee__c = attendeeId,
            Ticket_Type__c = ticketTypeId,
            Queue_Position__c = nextPosition,
            Status__c = 'Waiting'
        );
        insert entry;
        return entry;
    }

    @AuraEnabled
    public static Booking__c acceptOffer(Id waitlistId) {
        if (waitlistId == null) {
            throw new AuraHandledException('A waitlist offer is required.');
        }
        List<Waitlist__c> entries = [
            SELECT Id, Event__c, Attendee__c, Ticket_Type__c, Status__c, Offer_Expiry__c
            FROM Waitlist__c
            WHERE Id = :waitlistId
            LIMIT 1
            FOR UPDATE
        ];
        if (entries.isEmpty() || entries[0].Status__c != 'Offered') {
            throw new AuraHandledException('This waitlist entry has no active offer.');
        }
        Waitlist__c entry = entries[0];
        if (entry.Offer_Expiry__c == null || entry.Offer_Expiry__c <= System.now()) {
            throw new AuraHandledException('This offer has expired. Expire it before accepting another offer.');
        }

        Booking__c booking = BookingController.createBooking(
            entry.Event__c,
            entry.Attendee__c,
            entry.Ticket_Type__c,
            1,
            null,
            false
        );
        entry.Status__c = 'Converted';
        update entry;
        return booking;
    }

    @AuraEnabled
    public static Waitlist__c expireOffer(Id waitlistId) {
        if (waitlistId == null) {
            throw new AuraHandledException('A waitlist offer is required.');
        }
        List<Waitlist__c> entries = [
            SELECT Id, Event__c, Ticket_Type__c, Status__c, Offer_Expiry__c
            FROM Waitlist__c
            WHERE Id = :waitlistId
            LIMIT 1
            FOR UPDATE
        ];
        if (entries.isEmpty() || entries[0].Status__c != 'Offered') {
            throw new AuraHandledException('This waitlist entry has no active offer.');
        }
        Waitlist__c entry = entries[0];
        entry.Status__c = 'Expired';
        update entry;
        promoteNextForTier(entry.Event__c, entry.Ticket_Type__c);
        return entry;
    }

    public static void promoteNextForTier(Id eventId, Id ticketTypeId) {
        if (eventId == null || ticketTypeId == null) {
            return;
        }
        List<Ticket_Type__c> ticketTypes = [
            SELECT Id, Event__c, Available_Quantity__c
            FROM Ticket_Type__c
            WHERE Id = :ticketTypeId
            LIMIT 1
            FOR UPDATE
        ];
        if (ticketTypes.isEmpty() || ticketTypes[0].Event__c != eventId ||
            ticketTypes[0].Available_Quantity__c == null ||
            ticketTypes[0].Available_Quantity__c <= 0) {
            return;
        }
        Datetime nowValue = System.now();
        List<Waitlist__c> activeOffers = [
            SELECT Id
            FROM Waitlist__c
            WHERE Event__c = :eventId
                AND Ticket_Type__c = :ticketTypeId
                AND Status__c = 'Offered'
                AND Offer_Expiry__c > :nowValue
            LIMIT 1
        ];
        if (!activeOffers.isEmpty()) {
            return;
        }
        List<Waitlist__c> waitingEntries = [
            SELECT Id
            FROM Waitlist__c
            WHERE Event__c = :eventId
                AND Ticket_Type__c = :ticketTypeId
                AND Status__c = 'Waiting'
            ORDER BY Queue_Position__c ASC NULLS LAST, CreatedDate ASC
            LIMIT 1
        ];
        if (waitingEntries.isEmpty()) {
            return;
        }
        waitingEntries[0].Status__c = 'Offered';
        waitingEntries[0].Offer_Expiry__c = nowValue.addHours(2);
        update waitingEntries[0];
    }
}
