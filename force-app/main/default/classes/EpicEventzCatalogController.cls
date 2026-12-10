public with sharing class EpicEventzCatalogController {
    @AuraEnabled(cacheable=true)
    public static List<Event__c> getPublishedEvents(String category, String city, Decimal maxPrice) {
        String categoryFilter = String.isBlank(category) ? null : category.trim();
        String cityFilter = String.isBlank(city) ? null : city.trim();
        String queryText =
            'SELECT Id, Name, Venue__c, Venue__r.Name, Venue__r.City__c, Event_Category__c, ' +
            'Event_Date__c, Description__c, Total_Capacity__c, Available_Tickets__c, ' +
            'Base_Price__c, Sales_Target__c, Status__c, Attendee_Count__c ' +
            'FROM Event__c WHERE Status__c = \'Published\'';

        if (categoryFilter != null) {
            queryText += ' AND Event_Category__c = :categoryFilter';
        }
        if (cityFilter != null) {
            queryText += ' AND Venue__r.City__c = :cityFilter';
        }
        if (maxPrice != null) {
            queryText += ' AND Base_Price__c <= :maxPrice';
        }
        queryText += ' ORDER BY Event_Date__c ASC NULLS LAST, Name ASC';
        return Database.query(queryText);
    }

    @AuraEnabled(cacheable=true)
    public static EpicEventzEventDetails getEventDetails(Id eventId) {
        Event__c eventRecord = getPublishedEvent(eventId);
        EpicEventzEventDetails details = new EpicEventzEventDetails();
        details.eventRecord = eventRecord;
        details.ticketTypes = [
            SELECT Id, Name, Event__c, Price__c, Total_Quantity__c, Available_Quantity__c
            FROM Ticket_Type__c
            WHERE Event__c = :eventId
                AND Is_Active__c = true
            ORDER BY Price__c ASC NULLS LAST, Name ASC
        ];
        return details;
    }

    @AuraEnabled(cacheable=true)
    public static List<Ticket_Type__c> getTicketTypes(Id eventId) {
        getPublishedEvent(eventId);
        return [
            SELECT Id, Name, Event__c, Price__c, Total_Quantity__c, Available_Quantity__c
            FROM Ticket_Type__c
            WHERE Event__c = :eventId
                AND Is_Active__c = true
            ORDER BY Price__c ASC NULLS LAST, Name ASC
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<EpicEventzRecommendedEvent> getRecommendations(Id attendeeId) {
        if (attendeeId == null) {
            throw new AuraHandledException('An attendee is required to generate recommendations.');
        }
        List<Attendee__c> attendees = [
            SELECT Id, Preferred_Category__c, Preferred_City__c, Max_Budget__c
            FROM Attendee__c
            WHERE Id = :attendeeId
            LIMIT 1
        ];
        if (attendees.isEmpty()) {
            throw new AuraHandledException('The attendee could not be found.');
        }
        Attendee__c attendee = attendees[0];
        Set<String> previouslyBookedCategories = new Set<String>();
        Datetime nowValue = System.now();
        for (Booking__c booking : [
            SELECT Event__r.Event_Category__c
            FROM Booking__c
            WHERE Attendee__c = :attendeeId
                AND Booking_Status__c = 'Confirmed'
                AND Event__r.Event_Date__c < :nowValue
                AND Event__r.Event_Category__c != null
        ]) {
            previouslyBookedCategories.add(booking.Event__r.Event_Category__c);
        }

        List<EpicEventzRecommendedEvent> recommendations = new List<EpicEventzRecommendedEvent>();
        for (Event__c eventRecord : [
            SELECT Id, Name, Venue__c, Venue__r.Name, Venue__r.City__c, Event_Category__c,
                Event_Date__c, Description__c, Total_Capacity__c, Available_Tickets__c,
                Base_Price__c, Sales_Target__c, Status__c, Attendee_Count__c
            FROM Event__c
            WHERE Status__c = 'Published'
            ORDER BY Event_Date__c ASC NULLS LAST, Name ASC
        ]) {
            EpicEventzRecommendedEvent recommendation = new EpicEventzRecommendedEvent();
            recommendation.eventRecord = eventRecord;
            recommendation.matchScore = 0;
            recommendation.reasonBadges = new List<String>();

            if (attendee.Preferred_Category__c != null &&
                attendee.Preferred_Category__c == eventRecord.Event_Category__c) {
                recommendation.matchScore += 40;
                recommendation.reasonBadges.add('Preferred category (+40)');
            }
            if (attendee.Max_Budget__c != null && eventRecord.Base_Price__c != null &&
                eventRecord.Base_Price__c <= attendee.Max_Budget__c) {
                recommendation.matchScore += 20;
                recommendation.reasonBadges.add('Within budget (+20)');
            }
            if (attendee.Preferred_City__c != null && eventRecord.Venue__r != null &&
                eventRecord.Venue__r.City__c != null &&
                attendee.Preferred_City__c.trim().equalsIgnoreCase(eventRecord.Venue__r.City__c.trim())) {
                recommendation.matchScore += 15;
                recommendation.reasonBadges.add('Preferred city (+15)');
            }
            if (eventRecord.Event_Category__c != null &&
                previouslyBookedCategories.contains(eventRecord.Event_Category__c)) {
                recommendation.matchScore += 25;
                recommendation.reasonBadges.add('Previously booked category (+25)');
            }
            recommendations.add(recommendation);
        }
        recommendations.sort();
        return recommendations;
    }

    private static Event__c getPublishedEvent(Id eventId) {
        if (eventId == null) {
            throw new AuraHandledException('An event is required.');
        }
        List<Event__c> events = [
            SELECT Id, Name, Venue__c, Venue__r.Name, Venue__r.City__c, Event_Category__c,
                Event_Date__c, Description__c, Total_Capacity__c, Available_Tickets__c,
                Base_Price__c, Sales_Target__c, Status__c, Attendee_Count__c
            FROM Event__c
            WHERE Id = :eventId AND Status__c = 'Published'
            LIMIT 1
        ];
        if (events.isEmpty()) {
            throw new AuraHandledException('The published event could not be found.');
        }
        return events[0];
    }
}
