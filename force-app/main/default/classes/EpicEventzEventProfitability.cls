public class EpicEventzEventProfitability {
    @AuraEnabled public Id eventId { get; set; }
    @AuraEnabled public String eventName { get; set; }
    @AuraEnabled public Decimal grossRevenue { get; set; }
    @AuraEnabled public Decimal salesTarget { get; set; }
    @AuraEnabled public Decimal totalRevenue { get; set; }
    @AuraEnabled public Decimal expenseTotal { get; set; }
    @AuraEnabled public Decimal netProfit { get; set; }
    @AuraEnabled public Decimal salesTargetProgress { get; set; }
}
