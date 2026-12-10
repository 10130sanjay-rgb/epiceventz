public class EpicEventzCheckInStats {
    @AuraEnabled public Id eventId { get; set; }
    @AuraEnabled public Integer totalTickets { get; set; }
    @AuraEnabled public Integer checkedIn { get; set; }
    @AuraEnabled public Integer notCheckedIn { get; set; }
    @AuraEnabled public Decimal checkInPercentage { get; set; }
}
