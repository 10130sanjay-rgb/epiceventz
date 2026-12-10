@IsTest
private class EpicEventzControllersTest {
    @TestSetup
    static void createTestData() {
        Venue__c puneVenue = new Venue__c(Name = 'Pune Venue', City__c = 'Pune', Capacity__c = 100);
        Venue__c mumbaiVenue = new Venue__c(Name = 'Mumbai Venue', City__c = 'Mumbai', Capacity__c = 100);
        insert new List<Venue__c>{ puneVenue, mumbaiVenue };

        Event__c techEvent = new Event__c(
            Name = 'Tech Summit',
            Venue__c = puneVenue.Id,
            Event_Category__c = 'Technology',
            Event_Date__c = System.now().addHours(12),
            Total_Capacity__c = 5,
            Available_Tickets__c = 5,
            Base_Price__c = 100,
            Sales_Target__c = 1000,
            Status__c = 'Published',
            Attendee_Count__c = 0
        );
        Event__c musicEvent = new Event__c(
            Name = 'Music Night',
            Venue__c = mumbaiVenue.Id,
            Event_Category__c = 'Music',
            Event_Date__c = System.now().addDays(3),
            Total_Capacity__c = 10,
            Available_Tickets__c = 10,
            Base_Price__c = 250,
            Sales_Target__c = 2000,
            Status__c = 'Published',
            Attendee_Count__c = 0
        );
        Event__c pastTechEvent = new Event__c(
            Name = 'Past Tech Event',
            Venue__c = puneVenue.Id,
            Event_Category__c = 'Technology',
            Event_Date__c = System.now().addDays(-1),
            Total_Capacity__c = 10,
            Available_Tickets__c = 10,
            Base_Price__c = 150,
            Sales_Target__c = 500,
            Status__c = 'Published',
            Attendee_Count__c = 0
        );
        insert new List<Event__c>{ techEvent, musicEvent, pastTechEvent };

        Ticket_Type__c standard = new Ticket_Type__c(
            Name = 'General',
            Event__c = techEvent.Id,
            Price__c = 100,
            Total_Quantity__c = 2,
            Available_Quantity__c = 2
        );
        Ticket_Type__c revenueTier = new Ticket_Type__c(
            Name = 'Premium',
            Event__c = techEvent.Id,
            Price__c = 100,
            Total_Quantity__c = 5,
            Available_Quantity__c = 5
        );
        Ticket_Type__c musicTier = new Ticket_Type__c(
            Name = 'Music VIP',
            Event__c = musicEvent.Id,
            Price__c = 250,
            Total_Quantity__c = 10,
            Available_Quantity__c = 10
        );
        insert new List<Ticket_Type__c>{ standard, revenueTier, musicTier };
        Ticket_Type__c historyTier = new Ticket_Type__c(
            Name = 'History Tier',
            Event__c = pastTechEvent.Id,
            Price__c = 150,
            Total_Quantity__c = 10,
            Available_Quantity__c = 10
        );
        insert historyTier;

        Attendee__c primaryAttendee = new Attendee__c(
            Name = 'Alex Primary',
            Email__c = 'alex.primary@example.com',
            Preferred_Category__c = 'Technology',
            Preferred_City__c = 'Pune',
            Max_Budget__c = 100,
            Past_Bookings_Count__c = 1,
            Past_No_Shows_Count__c = 1
        );
        Attendee__c secondAttendee = new Attendee__c(
            Name = 'Sam Second',
            Email__c = 'sam.second@example.com',
            Preferred_Category__c = 'Music',
            Preferred_City__c = 'Mumbai',
            Max_Budget__c = 300,
            Past_Bookings_Count__c = 0,
            Past_No_Shows_Count__c = 0
        );
        Attendee__c thirdAttendee = new Attendee__c(
            Name = 'Taylor Third',
            Email__c = 'taylor.third@example.com',
            Preferred_Category__c = 'Workshop',
            Preferred_City__c = 'Delhi',
            Max_Budget__c = 50,
            Past_Bookings_Count__c = 0,
            Past_No_Shows_Count__c = 0
        );
        insert new List<Attendee__c>{ primaryAttendee, secondAttendee, thirdAttendee };

        Booking__c historyBooking = new Booking__c(
            Booking_Reference__c = 'HISTORY-001',
            Event__c = pastTechEvent.Id,
            Attendee__c = primaryAttendee.Id,
            Ticket_Type__c = historyTier.Id,
            Quantity__c = 1,
            Total_Amount__c = 150,
            Booking_Status__c = 'Pending',
            Reminder_Confirmed__c = true
        );
        insert historyBooking;
        insert new Ticket__c(
            Booking__c = historyBooking.Id,
            Event__c = pastTechEvent.Id,
            Attendee__c = primaryAttendee.Id,
            QR_Token__c = 'EPZ-2026-HIST1',
            Check_In_Status__c = 'Not Checked In'
        );
        historyBooking.Booking_Status__c = 'Confirmed';
        update historyBooking;
    }

    @IsTest
    static void catalogFiltersDetailsAndRecommendations() {
        Event__c techEvent = findEvent('Tech Summit');
        Attendee__c attendee = findAttendee('alex.primary@example.com');

        Test.startTest();
        List<Event__c> filtered = EpicEventzCatalogController.getPublishedEvents(
            'Technology',
            'Pune',
            100
        );
        EpicEventzEventDetails details =
            EpicEventzCatalogController.getEventDetails(techEvent.Id);
        List<Ticket_Type__c> ticketTypes = EpicEventzCatalogController.getTicketTypes(techEvent.Id);
        List<EpicEventzRecommendedEvent> recommendations =
            EpicEventzCatalogController.getRecommendations(attendee.Id);
        Test.stopTest();

        System.assertEquals(1, filtered.size());
        System.assertEquals('Tech Summit', filtered[0].Name);
        System.assertEquals(2, details.ticketTypes.size());
        System.assertEquals(2, ticketTypes.size());
        System.assertEquals(3, recommendations.size());
        System.assertEquals('Tech Summit', recommendations[0].eventRecord.Name);
        System.assertEquals(100, recommendations[0].matchScore);
        System.assertEquals(4, recommendations[0].reasonBadges.size());
        System.assertEquals('Music Night',
            EpicEventzCatalogController.getPublishedEvents('Music', null, null)[0].Name);
        expectMissingEventDetails(null);
        expectMissingRecommendations(null);
    }

    @IsTest
    static void bookingDiscountDuplicateRiskAndInventory() {
        Event__c eventRecord = findEvent('Tech Summit');
        Ticket_Type__c ticketType = findTicketType('General');
        Attendee__c attendee = findAttendee('alex.primary@example.com');

        Test.startTest();
        Booking__c booking = BookingController.createBooking(
            eventRecord.Id, attendee.Id, ticketType.Id, 2, 'EPIC10', false
        );
        Test.stopTest();

        System.assertEquals(Decimal.valueOf('20'), booking.Discount_Amount__c);
        System.assertEquals(Decimal.valueOf('180'), booking.Total_Amount__c);
        System.assertEquals(Decimal.valueOf('60'), booking.Attendance_Risk_Score__c);
        System.assertEquals('Medium', booking.Risk_Level__c);
        System.assertEquals(Decimal.valueOf('0'),
            [SELECT Available_Quantity__c FROM Ticket_Type__c WHERE Id = :ticketType.Id]
                .Available_Quantity__c);
        System.assertEquals(Decimal.valueOf('3'),
            [SELECT Available_Tickets__c FROM Event__c WHERE Id = :eventRecord.Id]
                .Available_Tickets__c);
        expectBookingCreationFailure(eventRecord.Id, attendee.Id, ticketType.Id, 1, null);
        expectBookingCreationFailure(
            eventRecord.Id,
            findAttendee('sam.second@example.com').Id,
            ticketType.Id,
            1,
            null
        );
    }

    @IsTest
    static void paymentFailureAndRevenueRollups() {
        Event__c eventRecord = findEvent('Tech Summit');
        Ticket_Type__c tier = findTicketType('Premium');
        Attendee__c attendeeOne = findAttendee('alex.primary@example.com');
        Attendee__c attendeeTwo = findAttendee('sam.second@example.com');
        Attendee__c attendeeThree = findAttendee('taylor.third@example.com');

        Booking__c successBooking = BookingController.createBooking(
            eventRecord.Id, attendeeOne.Id, tier.Id, 1, 'EPIC10', true
        );
        Booking__c failedBooking = BookingController.createBooking(
            eventRecord.Id, attendeeTwo.Id, tier.Id, 1, null, true
        );
        Booking__c pendingBooking = BookingController.createBooking(
            eventRecord.Id, attendeeThree.Id, tier.Id, 1, null, true
        );

        Test.startTest();
        Payment__c successfulPayment = PaymentController.processPayment(
            successBooking.Id, 'UPI', true
        );
        Payment__c failedPayment = PaymentController.processPayment(
            failedBooking.Id, 'Card', false
        );
        insert new Payment__c(
            Booking__c = pendingBooking.Id,
            Amount__c = 75,
            Payment_Status__c = 'Pending',
            Payment_Method__c = 'NetBanking',
            Transaction_Id__c = 'PENDING-001'
        );
        insert new Event_Expense__c(
            Name = 'Venue charge',
            Event__c = eventRecord.Id,
            Category__c = 'Venue',
            Amount__c = 50
        );
        EpicEventzRevenueIntelligence revenue =
            PaymentController.getRevenueIntelligence(eventRecord.Id);
        String statusAfterPayment = [
            SELECT Booking_Status__c
            FROM Booking__c
            WHERE Id = :successBooking.Id
        ].Booking_Status__c;
        Payment__c refundedPayment = PaymentController.refundPayment(successfulPayment.Id);
        EpicEventzRevenueIntelligence afterRefund =
            PaymentController.getRevenueIntelligence(eventRecord.Id);
        Test.stopTest();

        System.assertEquals('Success', successfulPayment.Payment_Status__c);
        System.assertEquals('Failed', failedPayment.Payment_Status__c);
        System.assertEquals(1, [SELECT COUNT() FROM Ticket__c WHERE Booking__c = :successBooking.Id]);
        System.assertEquals('Confirmed', statusAfterPayment);
        System.assertEquals(Decimal.valueOf('90'), revenue.totalRevenue);
        System.assertEquals(Decimal.valueOf('90'), revenue.grossRevenue);
        System.assertEquals(Decimal.valueOf('100'), revenue.failedTotal);
        System.assertEquals(Decimal.valueOf('75'), revenue.pendingTotal);
        System.assertEquals(Decimal.valueOf('50'), revenue.expenseTotal);
        System.assertEquals(Decimal.valueOf('40'), revenue.netProfit);
        System.assertEquals(Decimal.valueOf('9.00'), revenue.salesTargetProgress);
        System.assertEquals(1, revenue.eventProfitability.size());
        System.assertEquals('Refunded', refundedPayment.Payment_Status__c);
        System.assertEquals(Decimal.valueOf('0'), afterRefund.totalRevenue);
        System.assertEquals(Decimal.valueOf('90'), afterRefund.refundedTotal);
        System.assertEquals(Decimal.valueOf('90'), afterRefund.grossRevenue);
        System.assertEquals(Decimal.valueOf('-50'), afterRefund.netProfit);
        System.assertEquals('Cancelled',
            [SELECT Booking_Status__c FROM Booking__c WHERE Id = :successBooking.Id].Booking_Status__c);
        expectRefundFailure(successfulPayment.Id);
        expectPaymentMethodFailure(failedBooking.Id, 'Bitcoin');
    }

    @IsTest
    static void financialDashboardReturnsScopedAndGlobalLedgers() {
        Event__c techEvent = findEvent('Tech Summit');
        Attendee__c attendee = findAttendee('alex.primary@example.com');
        Ticket_Type__c tier = findTicketType('Premium');
        Booking__c booking = BookingController.createBooking(
            techEvent.Id, attendee.Id, tier.Id, 1, null, true
        );
        PaymentController.processPayment(booking.Id, 'UPI', true);
        Event__c musicEvent = findEvent('Music Night');
        Booking__c musicBooking = BookingController.createBooking(
            musicEvent.Id,
            findAttendee('sam.second@example.com').Id,
            findTicketType('Music VIP').Id,
            1,
            null,
            true
        );
        PaymentController.processPayment(musicBooking.Id, 'Card', true);
        insert new Event_Expense__c(
            Name = 'Financial dashboard venue',
            Event__c = techEvent.Id,
            Category__c = 'Venue',
            Amount__c = 35
        );
        insert new Event_Expense__c(
            Name = 'Financial dashboard music',
            Event__c = musicEvent.Id,
            Category__c = 'Marketing',
            Amount__c = 60
        );

        Test.startTest();
        EpicEventzFinancialDashboardData eventData =
            EpicEventzOrganizerController.getFinancialDashboardData(techEvent.Id);
        EpicEventzFinancialDashboardData allEventsData =
            EpicEventzOrganizerController.getFinancialDashboardData(null);
        Test.stopTest();

        System.assertEquals(3, eventData.events.size());
        System.assertEquals(1, eventData.revenue.eventProfitability.size());
        System.assertEquals(Decimal.valueOf('100'), eventData.revenue.grossRevenue);
        System.assertEquals(1, eventData.expenses.size());
        System.assertEquals(1, eventData.payments.size());
        System.assertEquals(techEvent.Id, eventData.payments[0].Booking__r.Event__c);
        System.assertEquals(3, allEventsData.revenue.eventProfitability.size());
        System.assertEquals(Decimal.valueOf('350'), allEventsData.revenue.grossRevenue);
        System.assertEquals(2, allEventsData.expenses.size());
        System.assertEquals(2, allEventsData.payments.size());
    }

    @IsTest
    static void successfulPaymentCheckInStatsAndSupport() {
        Event__c eventRecord = findEvent('Tech Summit');
        Ticket_Type__c tier = findTicketType('Premium');
        Attendee__c attendee = findAttendee('alex.primary@example.com');
        Booking__c booking = BookingController.createBooking(
            eventRecord.Id, attendee.Id, tier.Id, 2, null, true
        );
        PaymentController.processPayment(booking.Id, 'NetBanking', true);
        Ticket__c ticket = [
            SELECT Id, QR_Token__c
            FROM Ticket__c
            WHERE Booking__c = :booking.Id
            LIMIT 1
        ];

        Test.startTest();
        Ticket__c checkedInTicket = CheckInController.checkIn(ticket.QR_Token__c);
        EpicEventzCheckInStats stats = CheckInController.getCheckInStats(eventRecord.Id);
        List<Ticket__c> recentCheckIns = CheckInController.getRecentCheckIns(eventRecord.Id);
        Feedback__c positive = CheckInController.submitFeedback(
            eventRecord.Id, attendee.Id, 4, 'Great event'
        );
        Feedback__c neutral = CheckInController.submitFeedback(
            eventRecord.Id, attendee.Id, 3, 'It was fine'
        );
        Feedback__c negative = CheckInController.submitFeedback(
            eventRecord.Id, attendee.Id, 2, 'Could be better'
        );
        Test.stopTest();

        System.assert(checkedInTicket.QR_Token__c.startsWith('EPZ-2026-'));
        System.assertEquals('Checked In', checkedInTicket.Check_In_Status__c);
        System.assertNotEquals(null, checkedInTicket.Checked_In_At__c);
        System.assertEquals(2, stats.totalTickets);
        System.assertEquals(1, stats.checkedIn);
        System.assertEquals(Decimal.valueOf('50.00'), stats.checkInPercentage);
        System.assertEquals(1, recentCheckIns.size());
        System.assertEquals(checkedInTicket.Id, recentCheckIns[0].Id);
        System.assertEquals('Alex Primary', recentCheckIns[0].Attendee__r.Name);
        System.assertEquals('Positive', positive.Sentiment__c);
        System.assertEquals('Neutral', neutral.Sentiment__c);
        System.assertEquals('Negative', negative.Sentiment__c);
        expectCheckInFailure(ticket.QR_Token__c);
        expectCheckInFailure('EPZ-2026-XXXXX');
        expectFeedbackFailure(eventRecord.Id, attendee.Id, 6);
        System.assert(CheckInController.answerSupportQuestion('How do waitlists work?').contains('two hours'));
        System.assert(CheckInController.answerSupportQuestion('Can I get a refund?').contains('refunds'));
        System.assert(CheckInController.answerSupportQuestion('What is my ticket status?').contains('QR token'));
        System.assert(CheckInController.answerSupportQuestion('How do events work?').contains('published events'));
        System.assert(CheckInController.answerSupportQuestion('Other').contains('I can help'));
        System.assert(CheckInController.answerSupportQuestion(null).contains('Ask about'));
    }

    @IsTest
    static void waitlistPromotionAcceptanceAndExpiry() {
        Event__c eventRecord = findEvent('Tech Summit');
        Ticket_Type__c tier = findTicketType('General');
        Attendee__c firstAttendee = findAttendee('alex.primary@example.com');
        Attendee__c secondAttendee = findAttendee('sam.second@example.com');
        Attendee__c thirdAttendee = findAttendee('taylor.third@example.com');
        Booking__c booking = BookingController.createBooking(
            eventRecord.Id, firstAttendee.Id, tier.Id, 2, null, true
        );
        PaymentController.processPayment(booking.Id, 'UPI', true);

        Waitlist__c firstEntry = WaitlistController.addToWaitlist(
            eventRecord.Id, secondAttendee.Id, tier.Id
        );
        Waitlist__c secondEntry = WaitlistController.addToWaitlist(
            eventRecord.Id, thirdAttendee.Id, tier.Id
        );
        expectWaitlistAdditionFailure(eventRecord.Id, secondAttendee.Id, tier.Id);

        Test.startTest();
        PaymentController.cancelBooking(booking.Id);
        firstEntry = [
            SELECT Id, Status__c, Offer_Expiry__c
            FROM Waitlist__c
            WHERE Id = :firstEntry.Id
        ];
        Waitlist__c expired = WaitlistController.expireOffer(firstEntry.Id);
        secondEntry = [
            SELECT Id, Status__c, Offer_Expiry__c
            FROM Waitlist__c
            WHERE Id = :secondEntry.Id
        ];
        Booking__c convertedBooking = WaitlistController.acceptOffer(secondEntry.Id);
        Test.stopTest();

        System.assertEquals('Offered', firstEntry.Status__c);
        System.assert(firstEntry.Offer_Expiry__c > System.now());
        System.assertEquals('Expired', expired.Status__c);
        System.assertEquals('Converted',
            [SELECT Status__c FROM Waitlist__c WHERE Id = :secondEntry.Id].Status__c);
        System.assertEquals('Pending', convertedBooking.Booking_Status__c);
        expectWaitlistAcceptanceFailure(firstEntry.Id);
        expectWaitlistAdditionFailure(
            eventRecord.Id,
            thirdAttendee.Id,
            findTicketType('Premium').Id
        );
    }

    @IsTest
    static void waitlistInventoryAndQueueAreEventFiltered() {
        Event__c techEvent = findEvent('Tech Summit');
        Event__c musicEvent = findEvent('Music Night');
        Ticket_Type__c techTier = findTicketType('General');
        Ticket_Type__c musicTier = findTicketType('Music VIP');
        Attendee__c firstAttendee = findAttendee('alex.primary@example.com');
        Attendee__c secondAttendee = findAttendee('sam.second@example.com');
        insert new List<Waitlist__c>{
            new Waitlist__c(
                Event__c = techEvent.Id,
                Attendee__c = firstAttendee.Id,
                Ticket_Type__c = techTier.Id,
                Queue_Position__c = 1,
                Status__c = 'Waiting'
            ),
            new Waitlist__c(
                Event__c = musicEvent.Id,
                Attendee__c = secondAttendee.Id,
                Ticket_Type__c = musicTier.Id,
                Queue_Position__c = 1,
                Status__c = 'Offered'
            )
        };

        List<Event__c> events = WaitlistController.getEvents();
        List<Ticket_Type__c> techTiers = WaitlistController.getTicketTiers(techEvent.Id);
        List<Ticket_Type__c> musicTiers = WaitlistController.getTicketTiers(musicEvent.Id);
        List<Ticket_Type__c> allTiers = WaitlistController.getTicketTiers(null);
        List<Waitlist__c> techQueue = WaitlistController.getQueue(techEvent.Id);
        List<Waitlist__c> allQueue = WaitlistController.getQueue(null);

        System.assertEquals(3, events.size());
        System.assertEquals(2, techTiers.size());
        System.assertEquals(1, musicTiers.size());
        System.assertEquals(3, allTiers.size());
        System.assertEquals(1, techQueue.size());
        System.assertEquals(2, allQueue.size());
        System.assertEquals(techEvent.Id, techQueue[0].Event__c);
    }

    @IsTest
    static void bookingCancellationRiskThresholdsAndValidation() {
        Event__c eventRecord = findEvent('Tech Summit');
        Ticket_Type__c tier = findTicketType('Premium');
        Attendee__c attendee = findAttendee('alex.primary@example.com');
        Booking__c booking = BookingController.createBooking(
            eventRecord.Id, attendee.Id, tier.Id, 1, 'OTHER', true
        );
        System.assertEquals(Decimal.valueOf('0'), booking.Discount_Amount__c);

        Test.startTest();
        Booking__c cancelled = BookingController.cancelBooking(booking.Id);
        Test.stopTest();
        System.assertEquals('Cancelled', cancelled.Booking_Status__c);
        System.assertEquals('Medium',
            [SELECT Risk_Level__c FROM Booking__c WHERE Id = :booking.Id].Risk_Level__c);
        System.assertEquals('High', BookingTriggerHandler.getRiskLevel(Decimal.valueOf('100')));
        System.assertEquals('Medium', BookingTriggerHandler.getRiskLevel(Decimal.valueOf('31')));
        System.assertEquals(Decimal.valueOf('120'), BookingTriggerHandler.calculateRiskScore(
            new Attendee__c(Past_No_Shows_Count__c = 3),
            new Event__c(Event_Date__c = System.now().addHours(1)),
            false,
            'Pending'
        ));
        expectBookingCancellationFailure(booking.Id);
        expectBookingCreationFailure(eventRecord.Id, attendee.Id, tier.Id, 0, null);
        expectBookingCreationFailure(
            eventRecord.Id,
            attendee.Id,
            findTicketType('Music VIP').Id,
            1,
            null
        );
    }

    @IsTest
    static void bookingConfirmationAndRiskFlowsRunOnce() {
        Event__c techEvent = findEvent('Tech Summit');
        Attendee__c attendee = [
            SELECT Id, Past_Bookings_Count__c, Past_No_Shows_Count__c
            FROM Attendee__c
            WHERE Email__c = 'alex.primary@example.com'
        ];
        attendee.Past_No_Shows_Count__c = 5;
        update attendee;
        Decimal previousBookingCount = attendee.Past_Bookings_Count__c;
        Booking__c booking = BookingController.createBooking(
            techEvent.Id,
            attendee.Id,
            findTicketType('General').Id,
            1,
            null,
            false
        );
        Ticket__c ticket = new Ticket__c(
            Booking__c = booking.Id,
            Event__c = techEvent.Id,
            Attendee__c = attendee.Id,
            QR_Token__c = 'EPZ-2026-EML01',
            Check_In_Status__c = 'Not Checked In'
        );
        insert ticket;
        booking.Booking_Status__c = 'Confirmed';
        update booking;

        Attendee__c updatedAttendee = [
            SELECT Past_Bookings_Count__c
            FROM Attendee__c
            WHERE Id = :attendee.Id
        ];
        Booking__c updatedBooking = [
            SELECT Risk_Level__c, Booking_Confirmation_Email_Sent__c
            FROM Booking__c
            WHERE Id = :booking.Id
        ];
        System.assertEquals(previousBookingCount + 1, updatedAttendee.Past_Bookings_Count__c);
        System.assertEquals('High', updatedBooking.Risk_Level__c);
        System.assertEquals(true, updatedBooking.Booking_Confirmation_Email_Sent__c);

        Test.startTest();
        EpicEventzEmailNotificationService.sendLifecycleEmails(
            new List<EpicEventzEmailNotificationService.NotificationRequest>{
                emailRequest(booking.Id, 'BOOKING_CONFIRMED'),
                emailRequest(ticket.Id, 'TICKET_CONFIRMED'),
                emailRequest(booking.Id, 'HIGH_RISK_ATTENDANCE')
            }
        );
        Integer emailInvocations = Limits.getEmailInvocations();
        Test.stopTest();
        System.assertEquals(1, emailInvocations);
    }

    @IsTest
    static void cancellationWaitlistAndInventoryEmailsSend() {
        Event__c musicEvent = findEvent('Music Night');
        Attendee__c attendee = findAttendee('sam.second@example.com');
        Booking__c cancelledBooking = BookingController.createBooking(
            musicEvent.Id,
            attendee.Id,
            findTicketType('Music VIP').Id,
            1,
            null,
            false
        );
        cancelledBooking.Booking_Status__c = 'Cancelled';
        update cancelledBooking;

        Waitlist__c offeredEntry = new Waitlist__c(
            Event__c = musicEvent.Id,
            Attendee__c = attendee.Id,
            Ticket_Type__c = findTicketType('Music VIP').Id,
            Queue_Position__c = 1,
            Status__c = 'Waiting'
        );
        insert offeredEntry;
        offeredEntry.Status__c = 'Offered';
        offeredEntry.Offer_Expiry__c = System.now().addHours(2);
        update offeredEntry;

        Test.startTest();
        EpicEventzEmailNotificationService.sendLifecycleEmails(
            new List<EpicEventzEmailNotificationService.NotificationRequest>{
                emailRequest(cancelledBooking.Id, 'BOOKING_CANCELLED'),
                emailRequest(offeredEntry.Id, 'WAITLIST_OFFERED'),
                emailRequest(musicEvent.Id, 'LOW_TICKET_INVENTORY')
            }
        );
        Integer emailInvocations = Limits.getEmailInvocations();
        Test.stopTest();
        System.assertEquals(1, emailInvocations);
    }

    @IsTest
    static void lowInventoryFlowMarksEventSoldOut() {
        Event__c eventRecord = findEvent('Tech Summit');
        eventRecord.Available_Tickets__c = 0;

        Test.startTest();
        update eventRecord;
        Test.stopTest();

        System.assertEquals(
            'Sold Out',
            [SELECT Status__c FROM Event__c WHERE Id = :eventRecord.Id].Status__c
        );
    }

    @IsTest
    static void reminderAndFeedbackEmailsSend() {
        Event__c eventRecord = findEvent('Tech Summit');
        Attendee__c attendee = findAttendee('alex.primary@example.com');
        Booking__c booking = BookingController.createBooking(
            eventRecord.Id,
            attendee.Id,
            findTicketType('Premium').Id,
            1,
            null,
            false
        );
        Ticket__c ticket = new Ticket__c(
            Booking__c = booking.Id,
            Event__c = eventRecord.Id,
            Attendee__c = attendee.Id,
            QR_Token__c = 'EPZ-2026-FDB01',
            Check_In_Status__c = 'Not Checked In'
        );
        insert ticket;
        booking.Booking_Status__c = 'Confirmed';
        update booking;
        ticket.Check_In_Status__c = 'Checked In';
        update ticket;

        Test.startTest();
        EpicEventzEmailNotificationService.sendLifecycleEmails(
            new List<EpicEventzEmailNotificationService.NotificationRequest>{
                emailRequest(booking.Id, 'BOOKING_REMINDER'),
                emailRequest(ticket.Id, 'POST_EVENT_FEEDBACK')
            }
        );
        Integer emailInvocations = Limits.getEmailInvocations();
        Test.stopTest();
        System.assertEquals(1, emailInvocations);
    }

    @IsTest
    static void getOrCreateAttendeeByEmailCreatesAndReusesProfile() {
        String email = 'portal.switch@example.com';

        Test.startTest();
        Attendee__c createdAttendee = EpicEventzPortalController.getOrCreateAttendeeByEmail(
            'Portal Switch User',
            '  ' + email + '  '
        );
        Attendee__c existingAttendee = EpicEventzPortalController.getOrCreateAttendeeByEmail(
            'A Different Display Name',
            email
        );
        Test.stopTest();

        System.assertNotEquals(null, createdAttendee.Id);
        System.assertEquals('Portal Switch User', createdAttendee.Name);
        System.assertEquals(email, createdAttendee.Email__c);
        System.assertEquals(createdAttendee.Id, existingAttendee.Id);
        System.assertEquals('Portal Switch User', existingAttendee.Name);
        System.assertEquals(1, [
            SELECT COUNT()
            FROM Attendee__c
            WHERE Email__c = :email
        ]);
    }

    @IsTest
    static void getOrCreateAttendeeByEmailRequiresNameAndEmail() {
        Boolean rejectedBlankName = false;
        try {
            EpicEventzPortalController.getOrCreateAttendeeByEmail(
                ' ',
                'portal.invalid@example.com'
            );
        } catch (AuraHandledException exceptionValue) {
            rejectedBlankName = true;
        }
        System.assert(rejectedBlankName);

        Boolean rejectedBlankEmail = false;
        try {
            EpicEventzPortalController.getOrCreateAttendeeByEmail(
                'Portal User',
                ' '
            );
        } catch (AuraHandledException exceptionValue) {
            rejectedBlankEmail = true;
        }
        System.assert(rejectedBlankEmail);

        String longName = '';
        for (Integer index = 0; index < 81; index++) {
            longName += 'A';
        }
        Boolean surfacedInsertError = false;
        try {
            EpicEventzPortalController.getOrCreateAttendeeByEmail(
                longName,
                'portal.long-name@example.com'
            );
        } catch (DmlException exceptionValue) {
            surfacedInsertError = true;
        }
        System.assert(surfacedInsertError);
    }

    @IsTest
    static void currentAttendeeIsProvisionedWhenMissing() {
        String currentEmail = UserInfo.getUserEmail();
        if (String.isBlank(currentEmail)) {
            System.assertEquals(null, EpicEventzPortalController.getCurrentAttendee());
            return;
        }

        Test.startTest();
        Attendee__c firstResolution = EpicEventzPortalController.getCurrentAttendee();
        Attendee__c secondResolution = EpicEventzPortalController.getCurrentAttendee();
        Test.stopTest();

        System.assertNotEquals(null, firstResolution);
        System.assertEquals(UserInfo.getName(), firstResolution.Name);
        System.assertEquals(currentEmail, firstResolution.Email__c);
        System.assertEquals(firstResolution.Id, secondResolution.Id);
        System.assertEquals(
            1,
            [SELECT COUNT() FROM Attendee__c WHERE Email__c = :currentEmail]
        );
    }

    @IsTest
    static void portalAndOrganizerExperienceApis() {
        Event__c techEvent = findEvent('Tech Summit');
        Attendee__c attendee = findAttendee('alex.primary@example.com');
        Ticket_Type__c standardTier = findTicketType('General');

        Attendee__c currentUserAttendee = new Attendee__c(
            Name = 'Current User',
            Email__c = UserInfo.getUserEmail()
        );
        if (!String.isBlank(currentUserAttendee.Email__c)) {
            insert currentUserAttendee;
        }

        Booking__c booking = BookingController.createBooking(
            techEvent.Id, attendee.Id, standardTier.Id, 1, null, true
        );
        PaymentController.processPayment(booking.Id, 'UPI', true);
        Ticket__c ticket = [
            SELECT Id
            FROM Ticket__c
            WHERE Booking__c = :booking.Id
            LIMIT 1
        ];

        Test.startTest();
        Attendee__c resolvedAttendee = EpicEventzPortalController.getCurrentAttendee();
        List<Booking__c> myBookings = EpicEventzPortalController.getMyBookings(attendee.Id);
        List<Waitlist__c> myWaitlist = EpicEventzPortalController.getMyWaitlistEntries(attendee.Id);
        List<Ticket__c> myTickets = EpicEventzPortalController.getMyTickets(attendee.Id);
        List<Booking__c> noBookings = EpicEventzPortalController.getMyBookings(null);
        List<Waitlist__c> noWaitlist = EpicEventzPortalController.getMyWaitlistEntries(null);
        List<Ticket__c> noTickets = EpicEventzPortalController.getMyTickets(null);
        EpicEventzOrganizerDashboardData dashboard =
            EpicEventzOrganizerController.getDashboardData(techEvent.Id);
        EpicEventzOrganizerDashboardData allEventsDashboard =
            EpicEventzOrganizerController.getDashboardDataForAllEvents();
        List<Event__c> organizerEvents = EpicEventzOrganizerController.getOrganizerEvents();
        List<Waitlist__c> allWaitlist =
            EpicEventzOrganizerController.getWaitlistQueue(null);
        Ticket_Type__c soldOutTier = [
            SELECT Id, Available_Quantity__c
            FROM Ticket_Type__c
            WHERE Id = :standardTier.Id
        ];
        soldOutTier.Available_Quantity__c = 0;
        update soldOutTier;
        Waitlist__c waitlistEntry = WaitlistController.addToWaitlist(
            techEvent.Id, findAttendee('sam.second@example.com').Id, standardTier.Id
        );
        List<Waitlist__c> eventWaitlist =
            EpicEventzOrganizerController.getWaitlistQueue(techEvent.Id);
        List<Ticket__c> checkInSamples =
            EpicEventzOrganizerController.getCheckInSamples(techEvent.Id);
        List<Ticket__c> noCheckInSamples =
            EpicEventzOrganizerController.getCheckInSamples(null);

        Venue__c venue = [SELECT Id FROM Venue__c WHERE Name = 'Pune Venue' LIMIT 1];
        Event__c createdEvent = EpicEventzOrganizerController.createEventAndTier(
            'Organizer Created Event',
            venue.Id,
            'Workshop',
            System.now().addDays(10),
            20,
            50,
            500,
            'Early Bird',
            40,
            10
        );
        Event_Expense__c expense = EpicEventzOrganizerController.createExpense(
            createdEvent.Id,
            'Workshop venue',
            'Venue',
            100
        );
        Booking__c reminderBooking = BookingController.createBooking(
            findEvent('Music Night').Id,
            findAttendee('sam.second@example.com').Id,
            findTicketType('Music VIP').Id,
            1,
            null,
            true
        );
        Boolean reminderSent = EpicEventzOrganizerController.sendReminder(reminderBooking.Id);
        Test.stopTest();

        System.assertEquals(UserInfo.getUserEmail(), resolvedAttendee.Email__c);
        System.assertEquals(2, myBookings.size());
        System.assertEquals(0, myWaitlist.size());
        System.assertEquals(2, myTickets.size());
        System.assertEquals(0, noBookings.size());
        System.assertEquals(0, noWaitlist.size());
        System.assertEquals(0, noTickets.size());
        System.assertNotEquals(null, dashboard.revenue);
        System.assertEquals(1, dashboard.totalBookings);
        System.assertEquals(1, dashboard.totalTickets);
        System.assertEquals(techEvent.Id, dashboard.selectedEventId);
        System.assertEquals(false, dashboard.allEvents);
        System.assertEquals(techEvent.Id, dashboard.selectedEvent.Id);
        System.assertEquals(2, dashboard.ticketTypes.size());
        System.assertEquals(1, dashboard.eventBookings.size());
        System.assertEquals(0, dashboard.eventExpenses.size());
        System.assertEquals(7, dashboard.dailyLabels.size());
        System.assertEquals(7, dashboard.dailyBookings.size());
        System.assertEquals(5, dashboard.categoryLabels.size());
        System.assertEquals(1, dashboard.recentBookings.size());
        System.assertEquals(2, allEventsDashboard.totalBookings);
        System.assertEquals(2, allEventsDashboard.totalTickets);
        System.assertEquals(true, allEventsDashboard.allEvents);
        System.assertEquals(null, allEventsDashboard.selectedEventId);
        System.assertEquals(3, allEventsDashboard.events.size());
        System.assert(organizerEvents.size() >= 3);
        System.assertEquals(0, allWaitlist.size());
        System.assertEquals(1, eventWaitlist.size());
        System.assertEquals(1, checkInSamples.size());
        System.assertEquals(0, noCheckInSamples.size());
        System.assertEquals('Draft', createdEvent.Status__c);
        System.assertEquals(createdEvent.Id, expense.Event__c);
        System.assertEquals('Waiting', waitlistEntry.Status__c);
        System.assert(reminderSent);
    }

    @IsTest
    static void organizerApiValidation() {
        Boolean missingEventRejected = false;
        try {
            EpicEventzOrganizerController.createEventAndTier(
                null, null, 'Technology', System.now().addDays(1), 10, 10, 100,
                'General', 10, 5
            );
        } catch (AuraHandledException exceptionValue) {
            missingEventRejected = true;
        }

        System.assert(missingEventRejected);

        Boolean invalidCategoryRejected = false;
        try {
            EpicEventzOrganizerController.createEventAndTier(
                'Invalid Category Event', null, 'Other', System.now().addDays(1),
                10, 10, 100, 'General', 10, 5
            );
        } catch (AuraHandledException exceptionValue) {
            invalidCategoryRejected = true;
        }
        System.assert(invalidCategoryRejected);

        Boolean invalidExpenseRejected = false;
        try {
            EpicEventzOrganizerController.createExpense(null, 'Expense', 'Venue', 10);
        } catch (AuraHandledException exceptionValue) {
            invalidExpenseRejected = true;
        }
        System.assert(invalidExpenseRejected);

        Boolean missingReminderRejected = false;
        try {
            EpicEventzOrganizerController.sendReminder(null);
        } catch (AuraHandledException exceptionValue) {
            missingReminderRejected = true;
        }
        System.assert(missingReminderRejected);
    }

    @IsTest
    static void organizerEventManagementActions() {
        Event__c eventToUpdate = findEvent('Tech Summit');
        Venue__c venue = [SELECT Id FROM Venue__c WHERE Name = 'Mumbai Venue' LIMIT 1];
        Event__c draftEvent = EpicEventzOrganizerController.createEventAndTier(
            'Manage Events Draft',
            venue.Id,
            'Workshop',
            System.now().addDays(12),
            8,
            75,
            800,
            'General',
            75,
            8
        );

        Test.startTest();
        EpicEventzOrganizerController.updateEvent(new Event__c(
            Id = eventToUpdate.Id,
            Name = 'Updated Tech Summit',
            Venue__c = venue.Id,
            Event_Category__c = 'Business',
            Event_Date__c = System.now().addDays(5),
            Total_Capacity__c = 8,
            Base_Price__c = 175,
            Sales_Target__c = 2500
        ));
        Event__c publishedEvent = EpicEventzOrganizerController.publishEvent(draftEvent.Id);
        EpicEventzOrganizerController.deleteEvent(draftEvent.Id);
        Test.stopTest();

        Event__c updatedEvent = [
            SELECT Name, Venue__c, Event_Category__c, Total_Capacity__c,
                Available_Tickets__c, Base_Price__c, Sales_Target__c
            FROM Event__c
            WHERE Id = :eventToUpdate.Id
        ];
        System.assertEquals('Updated Tech Summit', updatedEvent.Name);
        System.assertEquals(venue.Id, updatedEvent.Venue__c);
        System.assertEquals('Business', updatedEvent.Event_Category__c);
        System.assertEquals(8, updatedEvent.Total_Capacity__c);
        System.assertEquals(8, updatedEvent.Available_Tickets__c);
        System.assertEquals(175, updatedEvent.Base_Price__c);
        System.assertEquals(2500, updatedEvent.Sales_Target__c);
        System.assertEquals('Published', publishedEvent.Status__c);
        System.assertEquals(0, [SELECT COUNT() FROM Event__c WHERE Id = :draftEvent.Id]);
        System.assertEquals(
            0,
            [SELECT COUNT() FROM Ticket_Type__c WHERE Event__c = :draftEvent.Id]
        );
    }

    @IsTest
    static void organizerEventCanCreateAndUpdateMultipleTicketTiers() {
        Venue__c venue = [SELECT Id FROM Venue__c WHERE Name = 'Pune Venue' LIMIT 1];
        Event__c eventRecord = EpicEventzOrganizerController.saveEventWithTiers(
            new Event__c(
                Name = 'Tiered Organizer Event',
                Venue__c = venue.Id,
                Event_Category__c = 'Technology',
                Event_Date__c = System.now().addDays(15),
                Sales_Target__c = 5000
            ),
            new List<Ticket_Type__c>{
                new Ticket_Type__c(Name = 'Early Bird', Price__c = 160, Total_Quantity__c = 50),
                new Ticket_Type__c(Name = 'General', Price__c = 200, Total_Quantity__c = 150),
                new Ticket_Type__c(Name = 'VIP', Price__c = 400, Total_Quantity__c = 50)
            },
            new List<Id>()
        );

        System.assertEquals(250, eventRecord.Total_Capacity__c);
        System.assertEquals(250, eventRecord.Available_Tickets__c);
        System.assertEquals(160, eventRecord.Base_Price__c);

        Map<String, Ticket_Type__c> tiersByName = new Map<String, Ticket_Type__c>();
        for (Ticket_Type__c tier : EpicEventzOrganizerController.getEventTicketTiers(eventRecord.Id)) {
            tiersByName.put(tier.Name, tier);
            System.assertEquals(tier.Total_Quantity__c, tier.Available_Quantity__c);
        }
        System.assertEquals(3, tiersByName.size());

        EpicEventzOrganizerController.saveEventWithTiers(
            new Event__c(
                Id = eventRecord.Id,
                Name = 'Tiered Organizer Event Updated',
                Venue__c = venue.Id,
                Event_Category__c = 'Technology',
                Event_Date__c = System.now().addDays(20),
                Total_Capacity__c = 230,
                Base_Price__c = 180,
                Sales_Target__c = 6000
            ),
            new List<Ticket_Type__c>{
                new Ticket_Type__c(
                    Id = tiersByName.get('Early Bird').Id,
                    Name = 'Early Bird',
                    Price__c = 150,
                    Total_Quantity__c = 40
                ),
                new Ticket_Type__c(
                    Id = tiersByName.get('General').Id,
                    Name = 'General',
                    Price__c = 210,
                    Total_Quantity__c = 175
                )
            },
            new List<Id>{ tiersByName.get('VIP').Id }
        );

        Event__c updatedEvent = [
            SELECT Name, Total_Capacity__c, Available_Tickets__c, Base_Price__c
            FROM Event__c
            WHERE Id = :eventRecord.Id
        ];
        System.assertEquals('Tiered Organizer Event Updated', updatedEvent.Name);
        System.assertEquals(230, updatedEvent.Total_Capacity__c);
        System.assertEquals(230, updatedEvent.Available_Tickets__c);
        System.assertEquals(180, updatedEvent.Base_Price__c);
        System.assertEquals(2, [
            SELECT COUNT()
            FROM Ticket_Type__c
            WHERE Event__c = :eventRecord.Id
        ]);
        System.assertEquals(0, [
            SELECT COUNT()
            FROM Ticket_Type__c
            WHERE Id = :tiersByName.get('VIP').Id
        ]);
        System.assertEquals(
            40,
            [SELECT Available_Quantity__c FROM Ticket_Type__c WHERE Id = :tiersByName.get('Early Bird').Id]
                .Available_Quantity__c
        );
        System.assertEquals(
            175,
            [SELECT Available_Quantity__c FROM Ticket_Type__c WHERE Id = :tiersByName.get('General').Id]
                .Available_Quantity__c
        );
    }

    @IsTest
    static void organizerCanLoadBookingsWithRelatedPaymentAndTickets() {
        Booking__c historyBooking = [
            SELECT Id, Attendee__c, Event__c, Ticket_Type__c
            FROM Booking__c
            WHERE Booking_Reference__c = 'HISTORY-001'
            LIMIT 1
        ];
        insert new Payment__c(
            Booking__c = historyBooking.Id,
            Amount__c = 150,
            Payment_Status__c = 'Success',
            Payment_Method__c = 'UPI',
            Transaction_Id__c = 'BOOKING-MGMT-001'
        );

        Test.startTest();
        List<Booking__c> bookings = EpicEventzOrganizerController.getAllBookings();
        Test.stopTest();

        Booking__c result;
        for (Booking__c booking : bookings) {
            if (booking.Id == historyBooking.Id) {
                result = booking;
                break;
            }
        }
        System.assertNotEquals(null, result);
        System.assertEquals('Past Tech Event', result.Event__r.Name);
        System.assertEquals('Alex Primary', result.Attendee__r.Name);
        System.assertEquals('alex.primary@example.com', result.Attendee__r.Email__c);
        System.assertEquals('History Tier', result.Ticket_Type__r.Name);
        System.assertEquals(1, result.Payments__r.size());
        System.assertEquals('Success', result.Payments__r[0].Payment_Status__c);
        System.assertEquals('UPI', result.Payments__r[0].Payment_Method__c);
        System.assertEquals('BOOKING-MGMT-001', result.Payments__r[0].Transaction_Id__c);
        System.assertEquals(1, result.Tickets__r.size());
        System.assertEquals('EPZ-2026-HIST1', result.Tickets__r[0].QR_Token__c);
        System.assertEquals('Not Checked In', result.Tickets__r[0].Check_In_Status__c);
    }

    @IsTest
    static void organizerCanCreateAndUpdateTicketTypeInventory() {
        Event__c techEvent = findEvent('Tech Summit');
        Test.startTest();
        Ticket_Type__c addedTier = EpicEventzOrganizerController.saveTicketType(
            new Ticket_Type__c(
                Event__c = techEvent.Id,
                Name = 'Organizer Premium',
                Price__c = 225,
                Total_Quantity__c = 3,
                Is_Active__c = true
            )
        );
        System.assertEquals(8, [
            SELECT Total_Capacity__c FROM Event__c WHERE Id = :techEvent.Id
        ].Total_Capacity__c);
        System.assertEquals(8, [
            SELECT Available_Tickets__c FROM Event__c WHERE Id = :techEvent.Id
        ].Available_Tickets__c);
        System.assertEquals(3, addedTier.Available_Quantity__c);

        addedTier.Total_Quantity__c = 6;
        addedTier.Price__c = 250;
        addedTier.Is_Active__c = false;
        Ticket_Type__c updatedTier = EpicEventzOrganizerController.saveTicketType(addedTier);
        List<Ticket_Type__c> ticketTypes = EpicEventzOrganizerController.getAllTicketTypes();
        Ticket_Type__c loadedTier;
        for (Ticket_Type__c tier : ticketTypes) {
            if (tier.Id == addedTier.Id) {
                loadedTier = tier;
            }
        }
        List<Ticket_Type__c> availableForSale =
            EpicEventzCatalogController.getTicketTypes(techEvent.Id);
        Boolean inactiveTierAvailableForSale = false;
        for (Ticket_Type__c tier : availableForSale) {
            if (tier.Id == addedTier.Id) {
                inactiveTierAvailableForSale = true;
            }
        }

        Ticket_Type__c historyTier = [
            SELECT Id, Event__c, Name, Price__c, Total_Quantity__c, Is_Active__c
            FROM Ticket_Type__c
            WHERE Name = 'History Tier'
            LIMIT 1
        ];
        historyTier.Total_Quantity__c = 8;
        Ticket_Type__c adjustedHistoryTier =
            EpicEventzOrganizerController.saveTicketType(historyTier);
        Test.stopTest();

        System.assertEquals(11, [
            SELECT Total_Capacity__c FROM Event__c WHERE Id = :techEvent.Id
        ].Total_Capacity__c);
        System.assertEquals(7, [
            SELECT Available_Tickets__c FROM Event__c WHERE Id = :techEvent.Id
        ].Available_Tickets__c);
        System.assertEquals(6, updatedTier.Available_Quantity__c);
        System.assertEquals(false, updatedTier.Is_Active__c);
        System.assertEquals('Published', loadedTier.Event__r.Status__c);
        System.assertEquals(8, [
            SELECT Total_Capacity__c FROM Event__c WHERE Id = :historyTier.Event__c
        ].Total_Capacity__c);
        System.assertEquals(7, [
            SELECT Available_Tickets__c FROM Event__c WHERE Id = :historyTier.Event__c
        ].Available_Tickets__c);
        System.assertEquals(7, adjustedHistoryTier.Available_Quantity__c);
        System.assert(ticketTypes.size() >= 4);
        System.assertEquals(false, inactiveTierAvailableForSale);
    }

    @IsTest
    static void organizerDeletePreservesBookingHistory() {
        Event__c eventWithHistory = findEvent('Past Tech Event');
        Boolean deletionRejected = false;
        try {
            EpicEventzOrganizerController.deleteEvent(eventWithHistory.Id);
        } catch (AuraHandledException exceptionValue) {
            deletionRejected = true;
        }

        System.assert(deletionRejected);
        System.assertEquals(1, [SELECT COUNT() FROM Event__c WHERE Id = :eventWithHistory.Id]);
        System.assertEquals(1, [SELECT COUNT() FROM Booking__c WHERE Event__c = :eventWithHistory.Id]);
        System.assertEquals(1, [SELECT COUNT() FROM Ticket__c WHERE Event__c = :eventWithHistory.Id]);
    }

    @IsTest
    static void organizerDashboardDefaultsToUpcomingPublishedEvent() {
        EpicEventzOrganizerDashboardData dashboard =
            EpicEventzOrganizerController.getDashboardData(null);

        System.assertEquals(findEvent('Tech Summit').Id, dashboard.selectedEventId);
        System.assertEquals(false, dashboard.allEvents);
        System.assertEquals(0, dashboard.totalBookings);
        System.assertEquals(3, dashboard.events.size());
    }

    @IsTest
    static void recommendationOrderingTieBreakers() {
        Datetime earlierDate = System.now();
        Datetime laterDate = earlierDate.addDays(1);
        EpicEventzRecommendedEvent recommended = new EpicEventzRecommendedEvent();
        recommended.matchScore = 90;
        recommended.eventRecord = new Event__c(Event_Date__c = earlierDate);

        EpicEventzRecommendedEvent lowerScore = new EpicEventzRecommendedEvent();
        lowerScore.matchScore = 80;
        lowerScore.eventRecord = new Event__c(Event_Date__c = earlierDate);
        System.assertEquals(-1, recommended.compareTo(lowerScore));
        System.assertEquals(1, lowerScore.compareTo(recommended));

        EpicEventzRecommendedEvent noDate = new EpicEventzRecommendedEvent();
        noDate.matchScore = 90;
        noDate.eventRecord = new Event__c();
        EpicEventzRecommendedEvent laterEvent = new EpicEventzRecommendedEvent();
        laterEvent.matchScore = 90;
        laterEvent.eventRecord = new Event__c(Event_Date__c = laterDate);
        System.assertEquals(1, noDate.compareTo(laterEvent));
        System.assertEquals(-1, laterEvent.compareTo(noDate));
        EpicEventzRecommendedEvent otherNoDate = new EpicEventzRecommendedEvent();
        otherNoDate.matchScore = 90;
        otherNoDate.eventRecord = new Event__c();
        System.assertEquals(0, noDate.compareTo(otherNoDate));

        EpicEventzRecommendedEvent sameDate = new EpicEventzRecommendedEvent();
        sameDate.matchScore = 90;
        sameDate.eventRecord = new Event__c(Event_Date__c = earlierDate);
        EpicEventzRecommendedEvent laterTie = new EpicEventzRecommendedEvent();
        laterTie.matchScore = 90;
        laterTie.eventRecord = new Event__c(Event_Date__c = laterDate);
        System.assertEquals(-1, sameDate.compareTo(laterTie));
        System.assertEquals(1, laterTie.compareTo(sameDate));
        EpicEventzRecommendedEvent sameDateTie = new EpicEventzRecommendedEvent();
        sameDateTie.matchScore = 90;
        sameDateTie.eventRecord = new Event__c(Event_Date__c = earlierDate);
        System.assertEquals(0, sameDate.compareTo(sameDateTie));
    }

    private static Event__c findEvent(String eventName) {
        return [SELECT Id, Name FROM Event__c WHERE Name = :eventName LIMIT 1];
    }

    private static Attendee__c findAttendee(String emailAddress) {
        return [SELECT Id, Email__c FROM Attendee__c WHERE Email__c = :emailAddress LIMIT 1];
    }

    private static EpicEventzEmailNotificationService.NotificationRequest emailRequest(
        Id recordId,
        String notificationType
    ) {
        EpicEventzEmailNotificationService.NotificationRequest request =
            new EpicEventzEmailNotificationService.NotificationRequest();
        request.recordId = recordId;
        request.notificationType = notificationType;
        return request;
    }

    private static Ticket_Type__c findTicketType(String ticketTypeName) {
        return [SELECT Id, Name FROM Ticket_Type__c WHERE Name = :ticketTypeName LIMIT 1];
    }

    private static void expectMissingEventDetails(Id eventId) {
        Boolean didThrow = false;
        try {
            EpicEventzCatalogController.getEventDetails(eventId);
        } catch (Exception exceptionValue) {
            didThrow = true;
        }
        System.assert(didThrow, 'Expected the operation to reject invalid input or state.');
    }

    private static void expectMissingRecommendations(Id attendeeId) {
        Boolean didThrow = false;
        try {
            EpicEventzCatalogController.getRecommendations(attendeeId);
        } catch (Exception exceptionValue) {
            didThrow = true;
        }
        System.assert(didThrow, 'Expected the operation to reject invalid input or state.');
    }

    private static void expectBookingCreationFailure(
        Id eventId,
        Id attendeeId,
        Id ticketTypeId,
        Integer quantity,
        String promoCode
    ) {
        Boolean didThrow = false;
        try {
            BookingController.createBooking(eventId, attendeeId, ticketTypeId, quantity, promoCode, true);
        } catch (Exception exceptionValue) {
            didThrow = true;
        }
        System.assert(didThrow, 'Expected booking creation to reject invalid input or state.');
    }

    private static void expectBookingCancellationFailure(Id bookingId) {
        Boolean didThrow = false;
        try {
            BookingController.cancelBooking(bookingId);
        } catch (Exception exceptionValue) {
            didThrow = true;
        }
        System.assert(didThrow, 'Expected cancellation to reject invalid state.');
    }

    private static void expectPaymentMethodFailure(Id bookingId, String methodValue) {
        Boolean didThrow = false;
        try {
            PaymentController.processPayment(bookingId, methodValue, true);
        } catch (Exception exceptionValue) {
            didThrow = true;
        }
        System.assert(didThrow, 'Expected an unsupported payment method to be rejected.');
    }

    private static void expectRefundFailure(Id paymentId) {
        Boolean didThrow = false;
        try {
            PaymentController.refundPayment(paymentId);
        } catch (Exception exceptionValue) {
            didThrow = true;
        }
        System.assert(didThrow, 'Expected refunding a non-successful payment to be rejected.');
    }

    private static void expectCheckInFailure(String qrToken) {
        Boolean didThrow = false;
        try {
            CheckInController.checkIn(qrToken);
        } catch (Exception exceptionValue) {
            didThrow = true;
        }
        System.assert(didThrow, 'Expected an invalid or duplicate check-in to be rejected.');
    }

    private static void expectFeedbackFailure(Id eventId, Id attendeeId, Decimal rating) {
        Boolean didThrow = false;
        try {
            CheckInController.submitFeedback(eventId, attendeeId, rating, 'Invalid rating');
        } catch (Exception exceptionValue) {
            didThrow = true;
        }
        System.assert(didThrow, 'Expected an invalid rating to be rejected.');
    }

    private static void expectWaitlistAdditionFailure(Id eventId, Id attendeeId, Id ticketTypeId) {
        Boolean didThrow = false;
        try {
            WaitlistController.addToWaitlist(eventId, attendeeId, ticketTypeId);
        } catch (Exception exceptionValue) {
            didThrow = true;
        }
        System.assert(didThrow, 'Expected waitlist addition to reject the request.');
    }

    private static void expectWaitlistAcceptanceFailure(Id waitlistId) {
        Boolean didThrow = false;
        try {
            WaitlistController.acceptOffer(waitlistId);
        } catch (Exception exceptionValue) {
            didThrow = true;
        }
        System.assert(didThrow, 'Expected an inactive offer to be rejected.');
    }
}
