public with sharing class PaymentController {
    @AuraEnabled
    public static Payment__c processPayment(Id bookingId, String paymentMethod, Boolean simulateSuccess) {
        if (bookingId == null) {
            throw new AuraHandledException('A booking is required.');
        }
        String normalizedMethod = normalizePaymentMethod(paymentMethod);
        List<Booking__c> bookings = [
            SELECT Id, Event__c, Attendee__c, Ticket_Type__c, Quantity__c, Total_Amount__c,
                Booking_Status__c
            FROM Booking__c
            WHERE Id = :bookingId
            LIMIT 1
            FOR UPDATE
        ];
        if (bookings.isEmpty()) {
            throw new AuraHandledException('The booking could not be found.');
        }
        Booking__c booking = bookings[0];
        if (booking.Booking_Status__c != 'Pending') {
            throw new AuraHandledException('Only pending bookings can be paid.');
        }
        List<Payment__c> successfulPayments = [
            SELECT Id
            FROM Payment__c
            WHERE Booking__c = :bookingId AND Payment_Status__c = 'Success'
            LIMIT 1
        ];
        if (!successfulPayments.isEmpty()) {
            throw new AuraHandledException('This booking already has a successful payment.');
        }

        Payment__c payment = new Payment__c(
            Booking__c = bookingId,
            Amount__c = booking.Total_Amount__c == null ? 0 : booking.Total_Amount__c,
            Payment_Status__c = simulateSuccess == true ? 'Success' : 'Failed',
            Payment_Method__c = normalizedMethod,
            Transaction_Id__c = 'TXN-' + EncodingUtil.convertToHex(Crypto.generateAesKey(128))
        );
        insert payment;

        if (simulateSuccess == true) {
            Integer ticketCount = booking.Quantity__c == null ? 0 : booking.Quantity__c.intValue();
            if (ticketCount <= 0) {
                throw new AuraHandledException('The booking has no valid ticket quantity.');
            }
            List<String> qrTokens = generateQrTokens(ticketCount);
            List<Ticket__c> tickets = new List<Ticket__c>();
            for (String token : qrTokens) {
                tickets.add(new Ticket__c(
                    Booking__c = booking.Id,
                    Event__c = booking.Event__c,
                    Attendee__c = booking.Attendee__c,
                    QR_Token__c = token,
                    Check_In_Status__c = 'Not Checked In'
                ));
            }
            insert tickets;

            booking.Booking_Status__c = 'Confirmed';
            update booking;
        }
        return payment;
    }

    @AuraEnabled
    public static Booking__c cancelBooking(Id bookingId) {
        return BookingController.cancelBooking(bookingId);
    }

    @AuraEnabled
    public static Payment__c refundPayment(Id paymentId) {
        if (paymentId == null) {
            throw new AuraHandledException('A payment is required.');
        }
        List<Payment__c> payments = [
            SELECT Id, Booking__c, Payment_Status__c, Booking__r.Booking_Status__c
            FROM Payment__c
            WHERE Id = :paymentId
            LIMIT 1
            FOR UPDATE
        ];
        if (payments.isEmpty() || payments[0].Payment_Status__c != 'Success') {
            throw new AuraHandledException('Only successful payments can be refunded.');
        }
        payments[0].Payment_Status__c = 'Refunded';
        update payments[0];
        if (payments[0].Booking__r.Booking_Status__c != 'Cancelled') {
            BookingController.cancelBooking(payments[0].Booking__c);
        }
        return payments[0];
    }

    @AuraEnabled(cacheable=true)
    public static EpicEventzRevenueIntelligence getRevenueIntelligence(Id eventId) {
        List<Event__c> events = eventId == null
            ? [
                SELECT Id, Name, Sales_Target__c
                FROM Event__c
                ORDER BY Name
            ]
            : [
                SELECT Id, Name, Sales_Target__c
                FROM Event__c
                WHERE Id = :eventId
            ];
        if (eventId != null && events.isEmpty()) {
            throw new AuraHandledException('The event could not be found.');
        }

        Set<Id> eventIds = new Set<Id>();
        Map<Id, EpicEventzEventProfitability> eventResults =
            new Map<Id, EpicEventzEventProfitability>();
        for (Event__c eventRecord : events) {
            eventIds.add(eventRecord.Id);
            EpicEventzEventProfitability result = new EpicEventzEventProfitability();
            result.eventId = eventRecord.Id;
            result.eventName = eventRecord.Name;
            result.grossRevenue = 0;
            result.salesTarget = eventRecord.Sales_Target__c == null
                ? 0
                : eventRecord.Sales_Target__c;
            result.totalRevenue = 0;
            result.expenseTotal = 0;
            result.netProfit = 0;
            result.salesTargetProgress = 0;
            eventResults.put(eventRecord.Id, result);
        }

        EpicEventzRevenueIntelligence intelligence = new EpicEventzRevenueIntelligence();
        intelligence.grossRevenue = 0;
        intelligence.totalRevenue = 0;
        intelligence.successTotal = 0;
        intelligence.pendingTotal = 0;
        intelligence.failedTotal = 0;
        intelligence.refundedTotal = 0;
        intelligence.expenseTotal = 0;
        intelligence.netProfit = 0;
        intelligence.salesTargetProgress = 0;
        Decimal totalSalesTarget = 0;

        if (!eventIds.isEmpty()) {
            for (AggregateResult aggregate : [
                SELECT Booking__r.Event__c eventId, Payment_Status__c paymentStatus,
                    SUM(Amount__c) amountTotal
                FROM Payment__c
                WHERE Booking__r.Event__c IN :eventIds
                GROUP BY Booking__r.Event__c, Payment_Status__c
            ]) {
                Id groupedEventId = (Id)aggregate.get('eventId');
                String paymentStatus = (String)aggregate.get('paymentStatus');
                Decimal amount = (Decimal)aggregate.get('amountTotal');
                if (amount == null) {
                    amount = 0;
                }
                if (paymentStatus == 'Success') {
                    intelligence.successTotal += amount;
                    eventResults.get(groupedEventId).totalRevenue += amount;
                    eventResults.get(groupedEventId).grossRevenue += amount;
                    intelligence.grossRevenue += amount;
                } else if (paymentStatus == 'Pending') {
                    intelligence.pendingTotal += amount;
                } else if (paymentStatus == 'Failed') {
                    intelligence.failedTotal += amount;
                } else if (paymentStatus == 'Refunded') {
                    intelligence.refundedTotal += amount;
                    eventResults.get(groupedEventId).grossRevenue += amount;
                    intelligence.grossRevenue += amount;
                }
            }

            for (AggregateResult aggregate : [
                SELECT Event__c eventId, SUM(Amount__c) expenseTotal
                FROM Event_Expense__c
                WHERE Event__c IN :eventIds
                GROUP BY Event__c
            ]) {
                Id groupedEventId = (Id)aggregate.get('eventId');
                Decimal amount = (Decimal)aggregate.get('expenseTotal');
                eventResults.get(groupedEventId).expenseTotal = amount == null ? 0 : amount;
            }
        }

        intelligence.totalRevenue = intelligence.successTotal;
        for (Event__c eventRecord : events) {
            EpicEventzEventProfitability result = eventResults.get(eventRecord.Id);
            result.netProfit = result.totalRevenue - result.expenseTotal;
            if (eventRecord.Sales_Target__c != null && eventRecord.Sales_Target__c > 0) {
                result.salesTargetProgress =
                    (result.totalRevenue / eventRecord.Sales_Target__c * 100).setScale(2);
            }
            intelligence.expenseTotal += result.expenseTotal;
            intelligence.netProfit += result.netProfit;
            if (eventRecord.Sales_Target__c != null && eventRecord.Sales_Target__c > 0) {
                totalSalesTarget += eventRecord.Sales_Target__c;
            }
        }
        intelligence.salesTargetProgress = totalSalesTarget == 0
            ? 0
            : (intelligence.totalRevenue / totalSalesTarget * 100).setScale(2);
        intelligence.eventProfitability = eventResults.values();
        return intelligence;
    }

    private static String normalizePaymentMethod(String paymentMethod) {
        if (String.isBlank(paymentMethod)) {
            throw new AuraHandledException('A payment method is required.');
        }
        String methodValue = paymentMethod.trim().toUpperCase();
        if (methodValue == 'UPI') {
            return 'UPI';
        }
        if (methodValue == 'CARD') {
            return 'Card';
        }
        if (methodValue == 'NETBANKING') {
            return 'NetBanking';
        }
        throw new AuraHandledException('Payment method must be UPI, Card, or NetBanking.');
    }

    private static List<String> generateQrTokens(Integer count) {
        Set<String> tokens = new Set<String>();
        while (tokens.size() < count) {
            tokens.add(newQrToken());
        }
        for (Integer attempt = 0; attempt < 10; attempt++) {
            Set<String> existingTokens = new Set<String>();
            for (Ticket__c ticket : [
                SELECT QR_Token__c
                FROM Ticket__c
                WHERE QR_Token__c IN :tokens
            ]) {
                existingTokens.add(ticket.QR_Token__c);
            }
            tokens.removeAll(existingTokens);
            while (tokens.size() < count) {
                tokens.add(newQrToken());
            }
            if (existingTokens.isEmpty()) {
                return new List<String>(tokens);
            }
        }
        throw new AuraHandledException('Unable to generate unique ticket QR tokens. Please retry.');
    }

    private static String newQrToken() {
        String randomHex = EncodingUtil.convertToHex(Crypto.generateAesKey(128)).toUpperCase();
        return 'EPZ-2026-' + randomHex.substring(0, 5);
    }
}
