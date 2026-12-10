public with sharing class EpicEventzOrganizerController {
    @AuraEnabled
    public static List<Event__c> getOrganizerEvents() {
        return [
            SELECT Id, Name, Description__c, Event_Date__c, Event_Category__c, Status__c,
                Total_Capacity__c, Available_Tickets__c, Attendee_Count__c, Venue__c,
                Base_Price__c, Sales_Target__c,
                Venue__r.Name, Venue__r.City__c, Venue__r.Address__c, Venue__r.Capacity__c
            FROM Event__c
            ORDER BY Event_Date__c DESC NULLS LAST
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Booking__c> getAllBookings() {
        return [
            SELECT Id, Name, Booking_Reference__c, Event__c, Event__r.Name,
                Attendee__c, Attendee__r.Name, Attendee__r.Email__c, Attendee__r.Phone__c,
                Ticket_Type__c, Ticket_Type__r.Name, Quantity__c, Total_Amount__c,
                Booking_Status__c, Promo_Code__c, Discount_Amount__c,
                Attendance_Risk_Score__c, Risk_Level__c, CreatedDate,
                (SELECT Id, Payment_Status__c, Payment_Method__c, Transaction_Id__c,
                    Amount__c, CreatedDate
                 FROM Payments__r
                 ORDER BY CreatedDate DESC),
                (SELECT Id, QR_Token__c, Check_In_Status__c, CreatedDate
                 FROM Tickets__r
                 ORDER BY CreatedDate ASC)
            FROM Booking__c
            ORDER BY CreatedDate DESC
        ];
    }

    @AuraEnabled
    public static List<Ticket_Type__c> getAllTicketTypes() {
        return [
            SELECT Id, Name, Event__c, Event__r.Name, Event__r.Event_Category__c,
                Event__r.Status__c,
                Price__c, Total_Quantity__c, Available_Quantity__c, Is_Active__c
            FROM Ticket_Type__c
            ORDER BY Event__r.Name, Name
        ];
    }

    @AuraEnabled
    public static Ticket_Type__c saveTicketType(Ticket_Type__c ticketType) {
        if (ticketType == null || ticketType.Event__c == null ||
            String.isBlank(ticketType.Name) || ticketType.Price__c == null ||
            ticketType.Price__c < 0 || ticketType.Total_Quantity__c == null ||
            ticketType.Total_Quantity__c <= 0 ||
            ticketType.Total_Quantity__c != ticketType.Total_Quantity__c.setScale(0)) {
            throw new AuraHandledException(
                'Choose an event and provide a tier name, non-negative price, and whole-number quantity greater than zero.'
            );
        }

        List<Event__c> parentEvents = [
            SELECT Id, Total_Capacity__c, Available_Tickets__c, Status__c
            FROM Event__c
            WHERE Id = :ticketType.Event__c
            LIMIT 1
            FOR UPDATE
        ];
        if (parentEvents.isEmpty()) {
            throw new AuraHandledException('The selected event could not be found or is not accessible.');
        }
        Event__c parentEvent = parentEvents[0];

        Ticket_Type__c existingTier;
        if (ticketType.Id != null) {
            List<Ticket_Type__c> existingTiers = [
                SELECT Id, Event__c, Total_Quantity__c, Is_Active__c
                FROM Ticket_Type__c
                WHERE Id = :ticketType.Id
                    AND Event__c = :ticketType.Event__c
                LIMIT 1
                FOR UPDATE
            ];
            if (existingTiers.isEmpty()) {
                throw new AuraHandledException('The ticket type could not be found for the selected event.');
            }
            existingTier = existingTiers[0];
        }

        Decimal reservedForTier = 0;
        if (existingTier != null) {
            List<AggregateResult> tierReservations = [
                SELECT SUM(Quantity__c) reservedQuantity
                FROM Booking__c
                WHERE Ticket_Type__c = :existingTier.Id
                    AND Booking_Status__c IN ('Pending', 'Confirmed')
            ];
            if (!tierReservations.isEmpty() && tierReservations[0].get('reservedQuantity') != null) {
                reservedForTier = (Decimal)tierReservations[0].get('reservedQuantity');
            }
        }
        if (ticketType.Total_Quantity__c < reservedForTier) {
            throw new AuraHandledException('Quantity cannot be lower than seats already reserved for this tier.');
        }

        Decimal previousTierQuantity = existingTier == null ||
            existingTier.Total_Quantity__c == null
            ? 0
            : existingTier.Total_Quantity__c;
        Decimal capacityDelta = ticketType.Total_Quantity__c - previousTierQuantity;
        Decimal currentCapacity = parentEvent.Total_Capacity__c == null
            ? 0
            : parentEvent.Total_Capacity__c;
        Decimal nextCapacity = currentCapacity + capacityDelta;

        Decimal eventReservations = 0;
        List<AggregateResult> eventReservationResults = [
            SELECT SUM(Quantity__c) reservedQuantity
            FROM Booking__c
            WHERE Event__c = :parentEvent.Id
                AND Booking_Status__c IN ('Pending', 'Confirmed')
        ];
        if (!eventReservationResults.isEmpty() &&
            eventReservationResults[0].get('reservedQuantity') != null) {
            eventReservations = (Decimal)eventReservationResults[0].get('reservedQuantity');
        }
        if (nextCapacity < eventReservations) {
            throw new AuraHandledException('Event capacity cannot be lower than seats already reserved.');
        }

        ticketType.Name = ticketType.Name.trim();
        ticketType.Available_Quantity__c = ticketType.Total_Quantity__c - reservedForTier;
        if (ticketType.Is_Active__c == null) {
            ticketType.Is_Active__c = existingTier == null ? true : existingTier.Is_Active__c;
        }
        upsert ticketType;

        parentEvent.Total_Capacity__c = nextCapacity;
        Decimal activeTierAvailability = 0;
        List<AggregateResult> activeTierInventory = [
            SELECT SUM(Available_Quantity__c) availableQuantity
            FROM Ticket_Type__c
            WHERE Event__c = :parentEvent.Id
                AND Is_Active__c = true
        ];
        if (!activeTierInventory.isEmpty() &&
            activeTierInventory[0].get('availableQuantity') != null) {
            activeTierAvailability =
                (Decimal)activeTierInventory[0].get('availableQuantity');
        }
        Decimal capacityAvailability = nextCapacity - eventReservations;
        parentEvent.Available_Tickets__c = parentEvent.Status__c == 'Sold Out'
            ? 0
            : (activeTierAvailability < capacityAvailability
                ? activeTierAvailability
                : capacityAvailability);
        update parentEvent;
        return ticketType;
    }

    @AuraEnabled
    public static EpicEventzOrganizerDashboardData getDashboardData(Id eventId) {
        return buildDashboardData(eventId, false);
    }

    @AuraEnabled(cacheable=true)
    public static EpicEventzOrganizerDashboardData getDashboardDataForAllEvents() {
        return buildDashboardData(null, true);
    }

    @AuraEnabled(cacheable=true)
    public static EpicEventzFinancialDashboardData getFinancialDashboardData(Id eventId) {
        EpicEventzFinancialDashboardData dashboard = new EpicEventzFinancialDashboardData();
        dashboard.events = [
            SELECT Id, Name, Sales_Target__c, Status__c
            FROM Event__c
            ORDER BY Name
        ];
        dashboard.revenue = PaymentController.getRevenueIntelligence(eventId);
        dashboard.expenses = new List<Event_Expense__c>();
        dashboard.payments = new List<Payment__c>();

        Set<Id> eventIds = new Set<Id>();
        if (eventId != null) {
            eventIds.add(eventId);
        } else {
            for (Event__c eventRecord : dashboard.events) {
                eventIds.add(eventRecord.Id);
            }
        }
        if (!eventIds.isEmpty()) {
            dashboard.expenses = [
                SELECT Id, Name, Event__c, Event__r.Name, Category__c, Amount__c, CreatedDate
                FROM Event_Expense__c
                WHERE Event__c IN :eventIds
                ORDER BY CreatedDate DESC
            ];
            dashboard.payments = [
                SELECT Id, Transaction_Id__c, Booking__r.Booking_Reference__c,
                    Booking__r.Event__c, Booking__r.Event__r.Name,
                    Payment_Method__c, Payment_Status__c, Amount__c, CreatedDate
                FROM Payment__c
                WHERE Booking__r.Event__c IN :eventIds
                ORDER BY CreatedDate DESC
                LIMIT 200
            ];
        }
        return dashboard;
    }

    private static EpicEventzOrganizerDashboardData buildDashboardData(
        Id eventId,
        Boolean includeAllEvents
    ) {
        EpicEventzOrganizerDashboardData dashboard = new EpicEventzOrganizerDashboardData();
        dashboard.events = [
            SELECT Id, Name, Description__c, Event_Category__c, Event_Date__c, Status__c,
                Total_Capacity__c, Available_Tickets__c, Attendee_Count__c,
                Venue__r.Name, Venue__r.City__c, Venue__r.Address__c, Venue__r.Capacity__c
            FROM Event__c
            ORDER BY Event_Date__c ASC NULLS LAST
        ];
        dashboard.allEvents = includeAllEvents;
        if (includeAllEvents) {
            dashboard.selectedEventId = null;
        } else if (eventId != null) {
            Boolean eventExists = false;
            for (Event__c eventRecord : dashboard.events) {
                if (eventRecord.Id == eventId) {
                    eventExists = true;
                    break;
                }
            }
            if (!eventExists) {
                throw new AuraHandledException('The selected event could not be found.');
            }
            dashboard.selectedEventId = eventId;
        } else {
            Event__c firstPublishedEvent;
            for (Event__c eventRecord : dashboard.events) {
                if (eventRecord.Status__c == 'Published') {
                    if (firstPublishedEvent == null) {
                        firstPublishedEvent = eventRecord;
                    }
                    if (eventRecord.Event_Date__c != null &&
                        eventRecord.Event_Date__c >= System.now()) {
                        firstPublishedEvent = eventRecord;
                        break;
                    }
                }
            }
            dashboard.selectedEventId = firstPublishedEvent?.Id;
        }
        if (dashboard.selectedEventId != null) {
            for (Event__c eventRecord : dashboard.events) {
                if (eventRecord.Id == dashboard.selectedEventId) {
                    dashboard.selectedEvent = eventRecord;
                    break;
                }
            }
        }

        Set<Id> selectedEventIds = new Set<Id>();
        if (includeAllEvents) {
            for (Event__c eventRecord : dashboard.events) {
                selectedEventIds.add(eventRecord.Id);
            }
            dashboard.revenue = PaymentController.getRevenueIntelligence(null);
        } else if (dashboard.selectedEventId != null) {
            selectedEventIds.add(dashboard.selectedEventId);
            dashboard.revenue = PaymentController.getRevenueIntelligence(dashboard.selectedEventId);
        } else {
            dashboard.revenue = emptyRevenueIntelligence();
        }
        dashboard.totalBookings = 0;
        dashboard.checkedInTickets = 0;
        dashboard.totalTickets = 0;
        dashboard.lowInventory = new List<Ticket_Type__c>();
        dashboard.ticketTypes = new List<Ticket_Type__c>();
        dashboard.eventExpenses = new List<Event_Expense__c>();
        dashboard.eventBookings = new List<Booking__c>();
        dashboard.waitlistCount = 0;
        dashboard.waitlistEntries = new List<Waitlist__c>();
        dashboard.dailyLabels = new List<String>();
        dashboard.dailyBookings = new List<Integer>();
        dashboard.dailyCheckIns = new List<Integer>();
        dashboard.dailyTicketSales = new List<Integer>();
        dashboard.categoryLabels = new List<String>();
        dashboard.categoryCounts = new List<Integer>();
        dashboard.recentBookings = new List<Booking__c>();
        dashboard.checkedInBookingIds = new List<Id>();

        for (AggregateResult aggregate : [
            SELECT Booking_Status__c bookingStatus, COUNT(Id) bookingCount
            FROM Booking__c
            WHERE Event__c IN :selectedEventIds
                AND Booking_Status__c IN ('Confirmed', 'Pending')
            GROUP BY Booking_Status__c
        ]) {
            dashboard.totalBookings += (Integer)aggregate.get('bookingCount');
        }

        for (AggregateResult aggregate : [
            SELECT Check_In_Status__c checkInStatus, COUNT(Id) ticketCount
            FROM Ticket__c
            WHERE Event__c IN :selectedEventIds
                AND Booking__r.Booking_Status__c = 'Confirmed'
            GROUP BY Check_In_Status__c
        ]) {
            Integer countValue = (Integer)aggregate.get('ticketCount');
            dashboard.totalTickets += countValue;
            if ((String)aggregate.get('checkInStatus') == 'Checked In') {
                dashboard.checkedInTickets += countValue;
            }
        }
        dashboard.checkInPercentage = dashboard.totalTickets == 0
            ? 0
            : ((Decimal)dashboard.checkedInTickets / dashboard.totalTickets * 100).setScale(1);

        Date today = Date.today();
        Date chartStart = today.addDays(-6);
        Date trendStart = today.addDays(-13);
        Date rangeEnd = today.addDays(1);
        Datetime trendStartDateTime = Datetime.newInstance(
            trendStart, Time.newInstance(0, 0, 0, 0)
        );
        Datetime rangeEndDateTime = Datetime.newInstance(
            rangeEnd, Time.newInstance(0, 0, 0, 0)
        );
        Map<Date, Integer> bookingsByDate = new Map<Date, Integer>();
        Map<Date, Integer> checkInsByDate = new Map<Date, Integer>();
        Map<Date, Decimal> ticketsByDate = new Map<Date, Decimal>();
        Map<Date, Decimal> revenueByDate = new Map<Date, Decimal>();
        for (AggregateResult aggregate : [
            SELECT DAY_ONLY(CreatedDate) activityDate, Booking_Status__c bookingStatus,
                COUNT(Id) bookingCount, SUM(Quantity__c) ticketCount
            FROM Booking__c
            WHERE CreatedDate >= :trendStartDateTime
                AND CreatedDate < :rangeEndDateTime
                AND Event__c IN :selectedEventIds
                AND Booking_Status__c IN ('Confirmed', 'Pending')
            GROUP BY DAY_ONLY(CreatedDate), Booking_Status__c
        ]) {
            Date activityDate = (Date)aggregate.get('activityDate');
            Integer bookingCount = (Integer)aggregate.get('bookingCount');
            Decimal ticketCount = (Decimal)aggregate.get('ticketCount');
            bookingsByDate.put(
                activityDate,
                (bookingsByDate.containsKey(activityDate) ? bookingsByDate.get(activityDate) : 0) +
                    bookingCount
            );
            if ((String)aggregate.get('bookingStatus') == 'Confirmed') {
                ticketsByDate.put(
                    activityDate,
                    (ticketsByDate.containsKey(activityDate) ? ticketsByDate.get(activityDate) : 0) +
                        (ticketCount == null ? 0 : ticketCount)
                );
            }
        }
        for (AggregateResult aggregate : [
            SELECT DAY_ONLY(Checked_In_At__c) activityDate, COUNT(Id) checkInCount
            FROM Ticket__c
            WHERE Checked_In_At__c >= :trendStartDateTime
                AND Checked_In_At__c < :rangeEndDateTime
                AND Event__c IN :selectedEventIds
                AND Check_In_Status__c = 'Checked In'
            GROUP BY DAY_ONLY(Checked_In_At__c)
        ]) {
            checkInsByDate.put(
                (Date)aggregate.get('activityDate'),
                (Integer)aggregate.get('checkInCount')
            );
        }
        for (AggregateResult aggregate : [
            SELECT DAY_ONLY(CreatedDate) activityDate, SUM(Amount__c) revenueTotal
            FROM Payment__c
            WHERE CreatedDate >= :trendStartDateTime
                AND CreatedDate < :rangeEndDateTime
                AND Booking__r.Event__c IN :selectedEventIds
                AND Payment_Status__c = 'Success'
            GROUP BY DAY_ONLY(CreatedDate)
        ]) {
            revenueByDate.put(
                (Date)aggregate.get('activityDate'),
                (Decimal)aggregate.get('revenueTotal')
            );
        }

        Decimal currentBookings = 0;
        Decimal previousBookings = 0;
        Decimal currentTickets = 0;
        Decimal previousTickets = 0;
        Decimal currentRevenue = 0;
        Decimal previousRevenue = 0;
        for (Integer dayOffset = 0; dayOffset < 14; dayOffset++) {
            Date activityDate = trendStart.addDays(dayOffset);
            Decimal bookingCount = bookingsByDate.containsKey(activityDate)
                ? bookingsByDate.get(activityDate) : 0;
            Decimal ticketCount = ticketsByDate.containsKey(activityDate)
                ? ticketsByDate.get(activityDate) : 0;
            Decimal checkInCount = checkInsByDate.containsKey(activityDate)
                ? checkInsByDate.get(activityDate) : 0;
            Decimal revenueAmount = revenueByDate.containsKey(activityDate)
                ? revenueByDate.get(activityDate) : 0;
            if (activityDate >= chartStart) {
                dashboard.dailyLabels.add(
                    Datetime.newInstance(activityDate, Time.newInstance(0, 0, 0, 0)).format('EEE')
                );
                dashboard.dailyBookings.add((Integer)bookingCount);
                dashboard.dailyCheckIns.add((Integer)checkInCount);
                dashboard.dailyTicketSales.add((Integer)ticketCount);
                currentBookings += bookingCount;
                currentTickets += ticketCount;
                currentRevenue += revenueAmount;
            } else {
                previousBookings += bookingCount;
                previousTickets += ticketCount;
                previousRevenue += revenueAmount;
            }
        }
        dashboard.bookingTrendPercent = calculateTrendPercent(currentBookings, previousBookings);
        dashboard.ticketTrendPercent = calculateTrendPercent(currentTickets, previousTickets);
        dashboard.revenueTrendPercent = calculateTrendPercent(currentRevenue, previousRevenue);

        Map<String, Integer> categoryCounts = new Map<String, Integer>();
        for (AggregateResult aggregate : [
            SELECT Event__r.Event_Category__c category, COUNT(Id) bookingCount
            FROM Booking__c
            WHERE Event__c IN :selectedEventIds
                AND Booking_Status__c IN ('Confirmed', 'Pending')
            GROUP BY Event__r.Event_Category__c
        ]) {
            String category = (String)aggregate.get('category');
            if (String.isNotBlank(category)) {
                categoryCounts.put(category, (Integer)aggregate.get('bookingCount'));
            }
        }
        for (String category : new List<String>{
            'Technology', 'Music', 'Workshop', 'Business', 'Sports'
        }) {
            dashboard.categoryLabels.add(category);
            dashboard.categoryCounts.add(categoryCounts.containsKey(category)
                ? categoryCounts.get(category) : 0);
        }

        for (Ticket_Type__c ticketType : [
            SELECT Id, Name, Event__c, Event__r.Name, Total_Quantity__c, Available_Quantity__c,
                Price__c
            FROM Ticket_Type__c
            WHERE Event__c IN :selectedEventIds
            ORDER BY Available_Quantity__c ASC NULLS LAST
            LIMIT 200
        ]) {
            dashboard.ticketTypes.add(ticketType);
            Decimal total = ticketType.Total_Quantity__c == null ? 0 : ticketType.Total_Quantity__c;
            Decimal available = ticketType.Available_Quantity__c == null
                ? 0
                : ticketType.Available_Quantity__c;
            if (available <= 5 || (total > 0 && available <= total * 0.10)) {
                dashboard.lowInventory.add(ticketType);
            }
        }
        dashboard.eventExpenses = [
            SELECT Id, Name, Event__c, Category__c, Amount__c, CreatedDate
            FROM Event_Expense__c
            WHERE Event__c IN :selectedEventIds
            ORDER BY CreatedDate DESC
            LIMIT 200
        ];
        dashboard.recentBookings = [
            SELECT Id, Booking_Reference__c, Booking_Status__c, CreatedDate, Quantity__c, Total_Amount__c,
                Event__r.Name, Event__r.Event_Category__c, Attendee__r.Name,
                Attendee__r.Email__c
            FROM Booking__c
            WHERE Event__c IN :selectedEventIds
                AND Booking_Status__c IN ('Confirmed', 'Pending')
            ORDER BY CreatedDate DESC
            LIMIT 25
        ];
        if (!includeAllEvents && dashboard.selectedEventId != null) {
            dashboard.eventBookings = [
                SELECT Id, Booking_Reference__c, Booking_Status__c, CreatedDate,
                    Quantity__c, Total_Amount__c, Ticket_Type__r.Name,
                    Attendee__r.Name, Attendee__r.Email__c
                FROM Booking__c
                WHERE Event__c = :dashboard.selectedEventId
                ORDER BY CreatedDate DESC
            ];
        }
        Set<Id> checkInBookingIds = includeAllEvents
            ? new Map<Id, Booking__c>(dashboard.recentBookings).keySet()
            : new Map<Id, Booking__c>(dashboard.eventBookings).keySet();
        if (!checkInBookingIds.isEmpty()) {
            for (Ticket__c ticket : [
                SELECT Booking__c
                FROM Ticket__c
                WHERE Booking__c IN :checkInBookingIds
                    AND Event__c IN :selectedEventIds
                    AND Check_In_Status__c = 'Checked In'
            ]) {
                if (!dashboard.checkedInBookingIds.contains(ticket.Booking__c)) {
                    dashboard.checkedInBookingIds.add(ticket.Booking__c);
                }
            }
        }
        dashboard.atRiskBookings = [
            SELECT Id, Booking_Reference__c, Event__c, Event__r.Name, Attendee__c,
                Attendee__r.Name, Attendee__r.Email__c, Quantity__c, Booking_Status__c,
                Attendance_Risk_Score__c, Risk_Level__c, Reminder_Confirmed__c
            FROM Booking__c
            WHERE Event__c IN :selectedEventIds
                AND Booking_Status__c IN ('Pending', 'Confirmed')
                AND Risk_Level__c IN ('Medium', 'High')
            ORDER BY Attendance_Risk_Score__c DESC
            LIMIT 50
        ];
        dashboard.waitlistEntries = [
            SELECT Id, Event__c, Attendee__r.Name, Ticket_Type__r.Name, Status__c,
                Queue_Position__c, Offer_Expiry__c, CreatedDate
            FROM Waitlist__c
            WHERE Event__c IN :selectedEventIds
            ORDER BY CreatedDate DESC
            LIMIT 200
        ];
        if (!selectedEventIds.isEmpty()) {
            dashboard.waitlistCount = [
                SELECT COUNT()
                FROM Waitlist__c
                WHERE Event__c IN :selectedEventIds
            ];
        }
        return dashboard;
    }

    private static EpicEventzRevenueIntelligence emptyRevenueIntelligence() {
        EpicEventzRevenueIntelligence revenue = new EpicEventzRevenueIntelligence();
        revenue.totalRevenue = 0;
        revenue.grossRevenue = 0;
        revenue.successTotal = 0;
        revenue.pendingTotal = 0;
        revenue.failedTotal = 0;
        revenue.refundedTotal = 0;
        revenue.expenseTotal = 0;
        revenue.netProfit = 0;
        revenue.salesTargetProgress = 0;
        revenue.eventProfitability = new List<EpicEventzEventProfitability>();
        return revenue;
    }

    private static Decimal calculateTrendPercent(Decimal currentValue, Decimal previousValue) {
        if (previousValue == 0) {
            return currentValue == 0 ? 0 : null;
        }
        return ((currentValue - previousValue) / previousValue * 100).setScale(1);
    }

    @AuraEnabled(cacheable=true)
    public static List<Waitlist__c> getWaitlistQueue(Id eventId) {
        if (eventId == null) {
            return [
                SELECT Id, Event__c, Event__r.Name, Attendee__c, Attendee__r.Name,
                    Attendee__r.Email__c, Ticket_Type__c, Ticket_Type__r.Name,
                    Queue_Position__c, Status__c, Offer_Expiry__c, CreatedDate
                FROM Waitlist__c
                ORDER BY Ticket_Type__r.Name, Queue_Position__c ASC NULLS LAST
                LIMIT 200
            ];
        }
        return [
            SELECT Id, Event__c, Event__r.Name, Attendee__c, Attendee__r.Name,
                Attendee__r.Email__c, Ticket_Type__c, Ticket_Type__r.Name,
                Queue_Position__c, Status__c, Offer_Expiry__c, CreatedDate
            FROM Waitlist__c
            WHERE Event__c = :eventId
            ORDER BY Ticket_Type__r.Name, Queue_Position__c ASC NULLS LAST
            LIMIT 200
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Ticket__c> getCheckInSamples(Id eventId) {
        if (eventId == null) {
            return new List<Ticket__c>();
        }
        return [
            SELECT Id, QR_Token__c, Check_In_Status__c, Event__c, Event__r.Name,
                Attendee__c, Attendee__r.Name, Booking__r.Booking_Status__c
            FROM Ticket__c
            WHERE Event__c = :eventId
                AND Check_In_Status__c = 'Not Checked In'
                AND Booking__r.Booking_Status__c = 'Confirmed'
            ORDER BY CreatedDate DESC
            LIMIT 5
        ];
    }

    @AuraEnabled
    public static Event__c createEventAndTier(
        String eventName,
        Id venueId,
        String category,
        Datetime eventDate,
        Decimal totalCapacity,
        Decimal basePrice,
        Decimal salesTarget,
        String ticketTypeName,
        Decimal ticketPrice,
        Decimal ticketQuantity
    ) {
        if (String.isBlank(eventName) || String.isBlank(category) || eventDate == null ||
            String.isBlank(ticketTypeName) || totalCapacity == null || totalCapacity <= 0 ||
            ticketQuantity == null || ticketQuantity <= 0 || ticketQuantity > totalCapacity ||
            ticketPrice == null || ticketPrice < 0) {
            throw new AuraHandledException('Complete the event and ticket details with valid amounts.');
        }
        Set<String> categories = new Set<String>{
            'Technology', 'Music', 'Business', 'Sports', 'Workshop'
        };
        if (!categories.contains(category)) {
            throw new AuraHandledException('Choose a supported event category.');
        }

        Event__c eventRecord = new Event__c(
            Name = eventName.trim(),
            Venue__c = venueId,
            Event_Category__c = category,
            Event_Date__c = eventDate,
            Total_Capacity__c = totalCapacity,
            Available_Tickets__c = totalCapacity,
            Base_Price__c = basePrice == null ? 0 : basePrice,
            Sales_Target__c = salesTarget == null ? 0 : salesTarget,
            Status__c = 'Draft',
            Attendee_Count__c = 0
        );
        insert eventRecord;
        insert new Ticket_Type__c(
            Name = ticketTypeName.trim(),
            Event__c = eventRecord.Id,
            Price__c = ticketPrice,
            Total_Quantity__c = ticketQuantity,
            Available_Quantity__c = ticketQuantity
        );
        return eventRecord;
    }

    @AuraEnabled(cacheable=true)
    public static List<Ticket_Type__c> getEventTicketTiers(Id eventId) {
        if (eventId == null) {
            return new List<Ticket_Type__c>();
        }
        return [
            SELECT Id, Name, Event__c, Price__c, Total_Quantity__c, Available_Quantity__c,
                Is_Active__c
            FROM Ticket_Type__c
            WHERE Event__c = :eventId
            ORDER BY Name
        ];
    }

    @AuraEnabled
    public static Event__c saveEventWithTiers(
        Event__c eventRecord,
        List<Ticket_Type__c> ticketTiers,
        List<Id> deletedTierIds
    ) {
        if (eventRecord == null || String.isBlank(eventRecord.Name) ||
            String.isBlank(eventRecord.Event_Category__c) || eventRecord.Event_Date__c == null) {
            throw new AuraHandledException('Provide an event name, category, and date.');
        }
        Set<String> categories = new Set<String>{
            'Technology', 'Music', 'Business', 'Sports', 'Workshop'
        };
        if (!categories.contains(eventRecord.Event_Category__c)) {
            throw new AuraHandledException('Choose a supported event category.');
        }
        if (ticketTiers == null || ticketTiers.isEmpty()) {
            throw new AuraHandledException('Add at least one ticket tier.');
        }

        Decimal tierCapacity = 0;
        Decimal lowestTierPrice;
        Set<String> tierNames = new Set<String>();
        for (Ticket_Type__c ticketTier : ticketTiers) {
            if (ticketTier == null || String.isBlank(ticketTier.Name) ||
                ticketTier.Price__c == null || ticketTier.Price__c < 0 ||
                ticketTier.Total_Quantity__c == null || ticketTier.Total_Quantity__c <= 0 ||
                ticketTier.Total_Quantity__c != ticketTier.Total_Quantity__c.setScale(0)) {
                throw new AuraHandledException(
                    'Each ticket tier needs a name, a valid price, and a whole-number quantity greater than zero.'
                );
            }
            String normalizedName = ticketTier.Name.trim().toLowerCase();
            if (tierNames.contains(normalizedName)) {
                throw new AuraHandledException('Ticket tier names must be unique for this event.');
            }
            tierNames.add(normalizedName);
            tierCapacity += ticketTier.Total_Quantity__c;
            lowestTierPrice = lowestTierPrice == null
                ? ticketTier.Price__c
                : Math.min(lowestTierPrice, ticketTier.Price__c);
        }

        Decimal eventCapacity = eventRecord.Total_Capacity__c == null
            ? tierCapacity
            : eventRecord.Total_Capacity__c;
        Decimal basePrice = eventRecord.Base_Price__c == null
            ? lowestTierPrice
            : eventRecord.Base_Price__c;
        if (eventCapacity <= 0 || eventCapacity != eventCapacity.setScale(0) ||
            basePrice < 0 ||
            (eventRecord.Sales_Target__c != null && eventRecord.Sales_Target__c < 0)) {
            throw new AuraHandledException('Event capacity, base price, or sales target is invalid.');
        }

        Event__c currentEvent;
        Map<Id, Ticket_Type__c> existingTiers = new Map<Id, Ticket_Type__c>();
        if (eventRecord.Id != null) {
            List<Event__c> currentEvents = [
                SELECT Id, Total_Capacity__c, Available_Tickets__c, Status__c
                FROM Event__c
                WHERE Id = :eventRecord.Id
                LIMIT 1
                FOR UPDATE
            ];
            if (currentEvents.isEmpty()) {
                throw new AuraHandledException('The event could not be found or is not accessible.');
            }
            currentEvent = currentEvents[0];
            existingTiers = new Map<Id, Ticket_Type__c>([
                SELECT Id, Name, Total_Quantity__c, Available_Quantity__c, Is_Active__c
                FROM Ticket_Type__c
                WHERE Event__c = :currentEvent.Id
                WITH SYSTEM_MODE
                FOR UPDATE
            ]);
        }

        Set<Id> deletedIds = new Set<Id>();
        if (deletedTierIds != null) {
            for (Id deletedId : deletedTierIds) {
                if (deletedId == null || deletedIds.contains(deletedId)) {
                    throw new AuraHandledException('The ticket tier removal list is invalid.');
                }
                deletedIds.add(deletedId);
            }
        }
        for (Id deletedId : deletedIds) {
            if (!existingTiers.containsKey(deletedId)) {
                throw new AuraHandledException('A ticket tier selected for removal does not belong to this event.');
            }
        }

        Set<Id> retainedTierIds = new Set<Id>();
        for (Ticket_Type__c ticketTier : ticketTiers) {
            if (ticketTier.Id != null) {
                if (!existingTiers.containsKey(ticketTier.Id) || deletedIds.contains(ticketTier.Id) ||
                    retainedTierIds.contains(ticketTier.Id)) {
                    throw new AuraHandledException('A ticket tier does not belong to this event or was submitted more than once.');
                }
                retainedTierIds.add(ticketTier.Id);
            }
        }
        if (currentEvent != null) {
            for (Id existingTierId : existingTiers.keySet()) {
                if (!retainedTierIds.contains(existingTierId) && !deletedIds.contains(existingTierId)) {
                    throw new AuraHandledException('Confirm removal of every ticket tier omitted from the update.');
                }
            }
        } else if (!deletedIds.isEmpty() || !retainedTierIds.isEmpty()) {
            throw new AuraHandledException('New events cannot reference existing ticket tiers.');
        }

        Map<Id, Decimal> reservedByTier = new Map<Id, Decimal>();
        Decimal eventReserved = 0;
        if (currentEvent != null) {
            for (AggregateResult result : [
                SELECT SUM(Quantity__c) reservedQuantity
                FROM Booking__c
                WHERE Event__c = :currentEvent.Id
                    AND Booking_Status__c IN ('Pending', 'Confirmed')
                WITH SYSTEM_MODE
            ]) {
                eventReserved = (Decimal)result.get('reservedQuantity');
            }
            if (eventReserved == null) {
                eventReserved = 0;
            }
            for (AggregateResult result : [
                SELECT Ticket_Type__c ticketTypeId, SUM(Quantity__c) reservedQuantity
                FROM Booking__c
                WHERE Event__c = :currentEvent.Id
                    AND Ticket_Type__c != null
                    AND Booking_Status__c IN ('Pending', 'Confirmed')
                WITH SYSTEM_MODE
                GROUP BY Ticket_Type__c
            ]) {
                reservedByTier.put(
                    (Id)result.get('ticketTypeId'),
                    (Decimal)result.get('reservedQuantity')
                );
            }
            if (eventCapacity < eventReserved) {
                throw new AuraHandledException('Event capacity cannot be lower than seats already reserved.');
            }
            List<Booking__c> tierBookings = [
                SELECT Id
                FROM Booking__c
                WHERE Ticket_Type__c IN :deletedIds
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            List<Waitlist__c> tierWaitlistEntries = [
                SELECT Id
                FROM Waitlist__c
                WHERE Ticket_Type__c IN :deletedIds
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            if (!tierBookings.isEmpty() || !tierWaitlistEntries.isEmpty()) {
                throw new AuraHandledException(
                    'A ticket tier with booking or waitlist history cannot be removed.'
                );
            }
        }

        Decimal tierReservedTotal = 0;
        for (Id tierId : retainedTierIds) {
            tierReservedTotal += reservedByTier.containsKey(tierId)
                ? reservedByTier.get(tierId)
                : 0;
        }
        if (tierCapacity < tierReservedTotal) {
            throw new AuraHandledException('Ticket tier quantities cannot be lower than seats already reserved.');
        }

        if (currentEvent == null) {
            eventRecord.Name = eventRecord.Name.trim();
            eventRecord.Total_Capacity__c = eventCapacity;
            eventRecord.Available_Tickets__c = eventCapacity;
            eventRecord.Base_Price__c = basePrice;
            eventRecord.Status__c = 'Draft';
            eventRecord.Attendee_Count__c = 0;
            insert eventRecord;
            currentEvent = eventRecord;
        } else {
            Decimal currentCapacity = currentEvent.Total_Capacity__c == null
                ? 0
                : currentEvent.Total_Capacity__c;
            Decimal currentAvailable = currentEvent.Available_Tickets__c == null
                ? currentCapacity
                : currentEvent.Available_Tickets__c;
            Decimal currentReserved = currentCapacity - currentAvailable;
            Event__c eventChanges = new Event__c(
                Id = currentEvent.Id,
                Name = eventRecord.Name.trim(),
                Venue__c = eventRecord.Venue__c,
                Event_Category__c = eventRecord.Event_Category__c,
                Event_Date__c = eventRecord.Event_Date__c,
                Total_Capacity__c = eventCapacity,
                Available_Tickets__c = eventCapacity - eventReserved,
                Base_Price__c = basePrice,
                Sales_Target__c = eventRecord.Sales_Target__c
            );
            if (currentEvent.Status__c == 'Sold Out' && eventCapacity > currentReserved) {
                eventChanges.Status__c = 'Published';
            }
            update eventChanges;
            currentEvent = eventChanges;
        }

        List<Ticket_Type__c> tiersToUpsert = new List<Ticket_Type__c>();
        for (Ticket_Type__c ticketTier : ticketTiers) {
            Decimal reserved = ticketTier.Id != null && reservedByTier.containsKey(ticketTier.Id)
                ? reservedByTier.get(ticketTier.Id)
                : 0;
            if (ticketTier.Total_Quantity__c < reserved) {
                throw new AuraHandledException(
                    'A ticket tier quantity cannot be lower than seats already reserved for that tier.'
                );
            }
            tiersToUpsert.add(new Ticket_Type__c(
                Id = ticketTier.Id,
                Name = ticketTier.Name.trim(),
                Event__c = currentEvent.Id,
                Price__c = ticketTier.Price__c,
                Total_Quantity__c = ticketTier.Total_Quantity__c,
                Available_Quantity__c = ticketTier.Total_Quantity__c - reserved,
                Is_Active__c = ticketTier.Id == null
                    ? true
                    : existingTiers.get(ticketTier.Id).Is_Active__c
            ));
        }

        List<Ticket_Type__c> tiersToDelete = new List<Ticket_Type__c>();
        for (Id deletedId : deletedIds) {
            tiersToDelete.add(new Ticket_Type__c(Id = deletedId));
        }
        if (!tiersToDelete.isEmpty()) {
            delete tiersToDelete;
        }
        upsert tiersToUpsert;
        return currentEvent;
    }

    @AuraEnabled
    public static Event__c updateEvent(Event__c eventRecord) {
        if (eventRecord == null || eventRecord.Id == null ||
            String.isBlank(eventRecord.Name) || String.isBlank(eventRecord.Event_Category__c) ||
            eventRecord.Event_Date__c == null || eventRecord.Total_Capacity__c == null ||
            eventRecord.Total_Capacity__c <= 0 || eventRecord.Base_Price__c == null ||
            eventRecord.Base_Price__c < 0 ||
            (eventRecord.Sales_Target__c != null && eventRecord.Sales_Target__c < 0)) {
            throw new AuraHandledException('Provide a name, category, date, positive capacity, and valid price.');
        }
        Set<String> categories = new Set<String>{
            'Technology', 'Music', 'Business', 'Sports', 'Workshop'
        };
        if (!categories.contains(eventRecord.Event_Category__c)) {
            throw new AuraHandledException('Choose a supported event category.');
        }

        List<Event__c> currentEvents = [
            SELECT Id, Total_Capacity__c, Available_Tickets__c, Status__c
            FROM Event__c
            WHERE Id = :eventRecord.Id
            LIMIT 1
            FOR UPDATE
        ];
        if (currentEvents.isEmpty()) {
            throw new AuraHandledException('The event could not be found or is not accessible.');
        }

        Event__c currentEvent = currentEvents[0];
        Decimal previousCapacity = currentEvent.Total_Capacity__c == null
            ? 0
            : currentEvent.Total_Capacity__c;
        Decimal previousAvailable = currentEvent.Available_Tickets__c == null
            ? previousCapacity
            : currentEvent.Available_Tickets__c;
        Decimal seatsSold = previousCapacity - previousAvailable;
        if (seatsSold < 0) {
            seatsSold = 0;
        }
        if (eventRecord.Total_Capacity__c < seatsSold) {
            throw new AuraHandledException('Capacity cannot be lower than the number of tickets already sold.');
        }

        Event__c changes = new Event__c(
            Id = currentEvent.Id,
            Name = eventRecord.Name.trim(),
            Venue__c = eventRecord.Venue__c,
            Event_Category__c = eventRecord.Event_Category__c,
            Event_Date__c = eventRecord.Event_Date__c,
            Total_Capacity__c = eventRecord.Total_Capacity__c,
            Available_Tickets__c = eventRecord.Total_Capacity__c - seatsSold,
            Base_Price__c = eventRecord.Base_Price__c,
            Sales_Target__c = eventRecord.Sales_Target__c
        );
        if (currentEvent.Status__c == 'Sold Out' &&
            eventRecord.Total_Capacity__c > seatsSold) {
            changes.Status__c = 'Published';
        }
        update changes;
        return changes;
    }

    @AuraEnabled
    public static Event__c publishEvent(Id eventId) {
        if (eventId == null) {
            throw new AuraHandledException('An event is required.');
        }
        List<Event__c> eventsToPublish = [
            SELECT Id, Status__c
            FROM Event__c
            WHERE Id = :eventId
            LIMIT 1
            FOR UPDATE
        ];
        if (eventsToPublish.isEmpty()) {
            throw new AuraHandledException('The event could not be found or is not accessible.');
        }
        Event__c eventRecord = eventsToPublish[0];
        if (eventRecord.Status__c != 'Draft') {
            throw new AuraHandledException('Only draft events can be published.');
        }
        eventRecord.Status__c = 'Published';
        update eventRecord;
        return eventRecord;
    }

    @AuraEnabled
    public static void deleteEvent(Id eventId) {
        if (eventId == null) {
            throw new AuraHandledException('An event is required.');
        }
        List<Event__c> eventsToDelete = [
            SELECT Id
            FROM Event__c
            WHERE Id = :eventId
            LIMIT 1
            FOR UPDATE
        ];
        if (eventsToDelete.isEmpty()) {
            throw new AuraHandledException('The event could not be found or is not accessible.');
        }
        List<Booking__c> linkedBookings = [
            SELECT Id
            FROM Booking__c
            WHERE Event__c = :eventId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        List<Ticket__c> linkedTickets = [
            SELECT Id
            FROM Ticket__c
            WHERE Event__c = :eventId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if (!linkedBookings.isEmpty() || !linkedTickets.isEmpty()) {
            throw new AuraHandledException(
                'Events with booking or ticket history cannot be deleted. Cancel the event to preserve its records.'
            );
        }

        List<Waitlist__c> waitlistEntries = [
            SELECT Id FROM Waitlist__c WHERE Event__c = :eventId WITH SYSTEM_MODE
        ];
        List<Feedback__c> feedbackEntries = [
            SELECT Id FROM Feedback__c WHERE Event__c = :eventId WITH SYSTEM_MODE
        ];
        if (!waitlistEntries.isEmpty()) {
            delete waitlistEntries;
        }
        if (!feedbackEntries.isEmpty()) {
            delete feedbackEntries;
        }
        delete eventsToDelete[0];
    }

    @AuraEnabled
    public static Event_Expense__c createExpense(
        Id eventId,
        String expenseName,
        String category,
        Decimal amount
    ) {
        if (eventId == null || String.isBlank(expenseName) || String.isBlank(category) ||
            amount == null || amount < 0) {
            throw new AuraHandledException('Event, expense name, category, and a valid amount are required.');
        }
        Event_Expense__c expense = new Event_Expense__c(
            Name = expenseName.trim(),
            Event__c = eventId,
            Category__c = category,
            Amount__c = amount
        );
        insert expense;
        return expense;
    }

    @AuraEnabled
    public static Boolean sendReminder(Id bookingId) {
        if (bookingId == null) {
            throw new AuraHandledException('A booking is required.');
        }
        List<Booking__c> bookings = [
            SELECT Id, Booking_Status__c, Event__r.Name, Event__r.Event_Date__c,
                Attendee__r.Name, Attendee__r.Email__c
            FROM Booking__c
            WHERE Id = :bookingId
                AND Booking_Status__c IN ('Pending', 'Confirmed')
            LIMIT 1
        ];
        if (bookings.isEmpty() || String.isBlank(bookings[0].Attendee__r.Email__c)) {
            throw new AuraHandledException('An active booking with an attendee email is required.');
        }
        Booking__c booking = bookings[0];
        Messaging.SingleEmailMessage reminder = new Messaging.SingleEmailMessage();
        reminder.setToAddresses(new List<String>{ booking.Attendee__r.Email__c });
        reminder.setSubject('Your EpicEventz booking: ' + booking.Event__r.Name);
        reminder.setPlainTextBody(
            'Hello ' + booking.Attendee__r.Name + ',\n\n' +
            'This is a reminder about your booking for ' + booking.Event__r.Name +
            '. Event date: ' + String.valueOf(booking.Event__r.Event_Date__c) +
            '. Please keep your ticket QR code ready for check-in.'
        );
        reminder.setSaveAsActivity(false);
        Messaging.SendEmailResult[] results = Messaging.sendEmail(
            new List<Messaging.SingleEmailMessage>{ reminder }
        );
        if (results.isEmpty() || !results[0].isSuccess()) {
            throw new AuraHandledException('The reminder could not be sent.');
        }
        return true;
    }
}
