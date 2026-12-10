public with sharing class EpicEventzPortalController {
    @AuraEnabled
    public static Attendee__c getOrCreateAttendeeByEmail(String name, String email) {
        String attendeeName = String.isBlank(name) ? null : name.trim();
        String attendeeEmail = String.isBlank(email) ? null : email.trim();
        if (attendeeName == null || attendeeEmail == null) {
            throw new AuraHandledException('Full name and email address are required.');
        }

        List<Attendee__c> attendees = [
            SELECT Id, Name, Email__c, Preferred_Category__c, Preferred_City__c, Max_Budget__c
            FROM Attendee__c
            WHERE Email__c = :attendeeEmail
            WITH USER_MODE
            LIMIT 1
        ];
        if (!attendees.isEmpty()) {
            return attendees[0];
        }

        Attendee__c attendee = new Attendee__c(
            Name = attendeeName,
            Email__c = attendeeEmail
        );
        try {
            insert as user attendee;
            return attendee;
        } catch (DmlException error) {
            if (error.getDmlStatusCode(0) != 'DUPLICATE_VALUE') {
                throw error;
            }
            attendees = [
                SELECT Id, Name, Email__c, Preferred_Category__c, Preferred_City__c, Max_Budget__c
                FROM Attendee__c
                WHERE Email__c = :attendeeEmail
                WITH USER_MODE
                LIMIT 1
            ];
            if (attendees.isEmpty()) {
                throw error;
            }
            return attendees[0];
        }
    }

    @AuraEnabled
    public static Attendee__c getCurrentAttendee() {
        String currentEmail = UserInfo.getUserEmail();
        if (String.isBlank(currentEmail)) {
            return null;
        }
        List<Attendee__c> attendees = [
            SELECT Id, Name, Email__c, Preferred_Category__c, Preferred_City__c, Max_Budget__c
            FROM Attendee__c
            WHERE Email__c = :currentEmail
            WITH USER_MODE
            LIMIT 1
        ];
        if (!attendees.isEmpty()) {
            return attendees[0];
        }

        Attendee__c attendee = new Attendee__c(
            Name = UserInfo.getName(),
            Email__c = currentEmail
        );
        try {
            insert as user attendee;
            return attendee;
        } catch (DmlException error) {
            if (error.getDmlStatusCode(0) != 'DUPLICATE_VALUE') {
                throw error;
            }
            attendees = [
                SELECT Id, Name, Email__c, Preferred_Category__c, Preferred_City__c, Max_Budget__c
                FROM Attendee__c
                WHERE Email__c = :currentEmail
                WITH USER_MODE
                LIMIT 1
            ];
            if (attendees.isEmpty()) {
                throw error;
            }
            return attendees[0];
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Booking__c> getMyBookings(Id attendeeId) {
        if (attendeeId == null) {
            return new List<Booking__c>();
        }
        return [
            SELECT Id, Name, Booking_Reference__c, Event__c, Event__r.Name, Event__r.Event_Date__c,
                Ticket_Type__c, Ticket_Type__r.Name, Quantity__c, Total_Amount__c,
                Booking_Status__c, Attendance_Risk_Score__c, Risk_Level__c, Reminder_Confirmed__c,
                CreatedDate
            FROM Booking__c
            WHERE Attendee__c = :attendeeId
            ORDER BY CreatedDate DESC
            LIMIT 100
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Waitlist__c> getMyWaitlistEntries(Id attendeeId) {
        if (attendeeId == null) {
            return new List<Waitlist__c>();
        }
        return [
            SELECT Id, Event__c, Event__r.Name, Attendee__c, Ticket_Type__c, Ticket_Type__r.Name,
                Queue_Position__c, Status__c, Offer_Expiry__c, CreatedDate
            FROM Waitlist__c
            WHERE Attendee__c = :attendeeId
            ORDER BY CreatedDate DESC
            LIMIT 100
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Ticket__c> getMyTickets(Id attendeeId) {
        if (attendeeId == null) {
            return new List<Ticket__c>();
        }
        return [
            SELECT Id, Booking__c, Event__c, Event__r.Name, Attendee__c, QR_Token__c,
                Check_In_Status__c, Checked_In_At__c, Booking__r.Booking_Status__c
            FROM Ticket__c
            WHERE Attendee__c = :attendeeId
            ORDER BY CreatedDate DESC
            LIMIT 100
        ];
    }
}
