public class EpicEventzFinancialDashboardData {
    @AuraEnabled public List<Event__c> events { get; set; }
    @AuraEnabled public EpicEventzRevenueIntelligence revenue { get; set; }
    @AuraEnabled public List<Event_Expense__c> expenses { get; set; }
    @AuraEnabled public List<Payment__c> payments { get; set; }
}
