public class EpicEventzEventDetails {
    @AuraEnabled public Event__c eventRecord { get; set; }
    @AuraEnabled public List<Ticket_Type__c> ticketTypes { get; set; }
}
