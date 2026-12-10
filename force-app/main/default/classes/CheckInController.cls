public with sharing class CheckInController {
    @AuraEnabled
    public static Ticket__c checkIn(String qrToken) {
        if (String.isBlank(qrToken)) {
            throw new AuraHandledException('A QR token is required.');
        }
        List<Ticket__c> tickets = [
            SELECT Id, Booking__c, Event__c, Attendee__c, QR_Token__c,
                Check_In_Status__c, Checked_In_At__c, Booking__r.Booking_Status__c
            FROM Ticket__c
            WHERE QR_Token__c = :qrToken.trim()
            LIMIT 1
            FOR UPDATE
        ];
        if (tickets.isEmpty()) {
            throw new AuraHandledException('The QR token is invalid.');
        }
        Ticket__c ticket = tickets[0];
        if (ticket.Booking__r.Booking_Status__c != 'Confirmed') {
            throw new AuraHandledException('Only confirmed bookings can be checked in.');
        }
        if (ticket.Check_In_Status__c == 'Checked In') {
            throw new AuraHandledException('This ticket has already been checked in.');
        }
        ticket.Check_In_Status__c = 'Checked In';
        ticket.Checked_In_At__c = System.now();
        update ticket;
        return ticket;
    }

    @AuraEnabled
    public static EpicEventzCheckInStats getCheckInStats(Id eventId) {
        if (eventId == null) {
            throw new AuraHandledException('An event is required.');
        }
        List<Event__c> events = [SELECT Id FROM Event__c WHERE Id = :eventId LIMIT 1];
        if (events.isEmpty()) {
            throw new AuraHandledException('The event could not be found.');
        }
        EpicEventzCheckInStats stats = new EpicEventzCheckInStats();
        stats.eventId = eventId;
        stats.totalTickets = 0;
        stats.checkedIn = 0;
        stats.notCheckedIn = 0;
        for (AggregateResult aggregate : [
            SELECT Check_In_Status__c checkInStatus, COUNT(Id) ticketCount
            FROM Ticket__c
            WHERE Event__c = :eventId
            GROUP BY Check_In_Status__c
        ]) {
            Integer countValue = (Integer)aggregate.get('ticketCount');
            stats.totalTickets += countValue;
            if ((String)aggregate.get('checkInStatus') == 'Checked In') {
                stats.checkedIn += countValue;
            } else {
                stats.notCheckedIn += countValue;
            }
        }
        stats.checkInPercentage = stats.totalTickets == 0
            ? 0
            : ((Decimal)stats.checkedIn / stats.totalTickets * 100).setScale(2);
        return stats;
    }

    @AuraEnabled
    public static List<Ticket__c> getRecentCheckIns(Id eventId) {
        if (eventId == null) {
            throw new AuraHandledException('An event is required.');
        }
        List<Event__c> events = [SELECT Id FROM Event__c WHERE Id = :eventId LIMIT 1];
        if (events.isEmpty()) {
            throw new AuraHandledException('The event could not be found.');
        }
        return [
            SELECT Id, Attendee__r.Name, Checked_In_At__c
            FROM Ticket__c
            WHERE Event__c = :eventId
                AND Check_In_Status__c = 'Checked In'
            ORDER BY Checked_In_At__c DESC NULLS LAST
            LIMIT 10
        ];
    }

    @AuraEnabled
    public static String answerSupportQuestion(String question) {
        if (String.isBlank(question)) {
            return 'Ask about events, waitlist offers, refunds, or ticket status.';
        }
        String normalizedQuestion = question.toLowerCase();
        if (normalizedQuestion.contains('waitlist') || normalizedQuestion.contains('wait list')) {
            return 'When a ticket tier sells out, join its waitlist. Offers go to the next person in queue and expire after two hours.';
        }
        if (normalizedQuestion.contains('refund') || normalizedQuestion.contains('cancel')) {
            return 'Cancelling a booking refunds its successful payments. A successful payment can also be refunded directly.';
        }
        if (normalizedQuestion.contains('ticket') || normalizedQuestion.contains('check in') ||
            normalizedQuestion.contains('check-in')) {
            return 'Tickets for confirmed bookings have a unique QR token. A ticket can be checked in once; its status then shows Checked In.';
        }
        if (normalizedQuestion.contains('event') || normalizedQuestion.contains('published')) {
            return 'The event catalog lists published events and supports category, city, and maximum-price filters.';
        }
        return 'I can help with published events, waitlist offers, refunds, and ticket status.';
    }

    @AuraEnabled
    public static Feedback__c submitFeedback(Id eventId, Id attendeeId, Decimal rating, String comments) {
        if (eventId == null || attendeeId == null || rating == null) {
            throw new AuraHandledException('Event, attendee, and rating are required.');
        }
        if (rating < 1 || rating > 5 || rating != rating.setScale(0)) {
            throw new AuraHandledException('Rating must be a whole number between 1 and 5.');
        }
        List<Event__c> events = [SELECT Id FROM Event__c WHERE Id = :eventId LIMIT 1];
        List<Attendee__c> attendees = [SELECT Id FROM Attendee__c WHERE Id = :attendeeId LIMIT 1];
        if (events.isEmpty() || attendees.isEmpty()) {
            throw new AuraHandledException('The event or attendee could not be found.');
        }
        String sentiment = rating >= 4 ? 'Positive' : rating == 3 ? 'Neutral' : 'Negative';
        Feedback__c feedback = new Feedback__c(
            Event__c = eventId,
            Attendee__c = attendeeId,
            Rating__c = rating,
            Sentiment__c = sentiment,
            Comments__c = comments
        );
        insert feedback;
        return feedback;
    }
}
