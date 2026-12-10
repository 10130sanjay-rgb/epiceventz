public class EpicEventzRecommendedEvent implements Comparable {
    @AuraEnabled public Event__c eventRecord { get; set; }
    @AuraEnabled public Integer matchScore { get; set; }
    @AuraEnabled public List<String> reasonBadges { get; set; }

    public Integer compareTo(Object otherValue) {
        EpicEventzRecommendedEvent other = (EpicEventzRecommendedEvent)otherValue;
        if (matchScore != other.matchScore) {
            return matchScore > other.matchScore ? -1 : 1;
        }
        if (eventRecord.Event_Date__c == null) {
            return other.eventRecord.Event_Date__c == null ? 0 : 1;
        }
        if (other.eventRecord.Event_Date__c == null) {
            return -1;
        }
        if (eventRecord.Event_Date__c == other.eventRecord.Event_Date__c) {
            return 0;
        }
        return eventRecord.Event_Date__c < other.eventRecord.Event_Date__c ? -1 : 1;
    }
}
