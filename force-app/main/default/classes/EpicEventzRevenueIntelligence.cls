public class EpicEventzRevenueIntelligence {
    @AuraEnabled public Decimal grossRevenue { get; set; }
    @AuraEnabled public Decimal totalRevenue { get; set; }
    @AuraEnabled public Decimal successTotal { get; set; }
    @AuraEnabled public Decimal pendingTotal { get; set; }
    @AuraEnabled public Decimal failedTotal { get; set; }
    @AuraEnabled public Decimal refundedTotal { get; set; }
    @AuraEnabled public Decimal expenseTotal { get; set; }
    @AuraEnabled public Decimal netProfit { get; set; }
    @AuraEnabled public Decimal salesTargetProgress { get; set; }
    @AuraEnabled public List<EpicEventzEventProfitability> eventProfitability { get; set; }
}
