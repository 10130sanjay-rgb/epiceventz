trigger BookingTrigger on Booking__c (before insert, before update, after insert, after update) {
    if (Trigger.isBefore) {
        BookingTriggerHandler.beforeSave(Trigger.new, Trigger.isInsert ? null : Trigger.oldMap);
    }
    if (Trigger.isAfter) {
        BookingTriggerHandler.afterSave(Trigger.new, Trigger.isInsert ? null : Trigger.oldMap);
    }
}
