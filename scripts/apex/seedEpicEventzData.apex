// Repeatable demo-data seed: matches records by their stable names, emails,
// booking references, transaction IDs, and QR tokens before inserting.
Set<String> venueNames = new Set<String>{
    'Chennai Trade Centre',
    'The Music Academy'
};
List<Venue__c> venueTemplates = new List<Venue__c>{
    new Venue__c(
        Name = 'Chennai Trade Centre',
        Address__c = 'C.T.C. Complex, Nandambakkam',
        City__c = 'Chennai',
        Capacity__c = 5000
    ),
    new Venue__c(
        Name = 'The Music Academy',
        Address__c = 'T.T.K. Road, Royapettah',
        City__c = 'Chennai',
        Capacity__c = 1200
    )
};
Map<String, Venue__c> venuesByName = new Map<String, Venue__c>();
for (Venue__c venue : [
    SELECT Id, Name
    FROM Venue__c
    WHERE Name IN :venueNames
]) {
    venuesByName.put(venue.Name, venue);
}
for (Venue__c venue : venueTemplates) {
    Venue__c existingVenue = venuesByName.get(venue.Name);
    if (existingVenue != null) {
        venue.Id = existingVenue.Id;
    }
}
upsert venueTemplates;
Map<String, Id> venueIds = new Map<String, Id>();
for (Venue__c venue : venueTemplates) {
    venueIds.put(venue.Name, venue.Id);
}

List<Event__c> eventTemplates = new List<Event__c>{
    new Event__c(
        Name = 'DEVWorld 2026',
        Venue__c = venueIds.get('Chennai Trade Centre'),
        Event_Category__c = 'Technology',
        Event_Date__c = Datetime.newInstance(2026, 12, 18, 9, 0, 0),
        Description__c = 'A full day of developer keynotes, hands-on labs, and community sessions.',
        Total_Capacity__c = 500,
        Available_Tickets__c = 500,
        Base_Price__c = 150,
        Sales_Target__c = 45000,
        Status__c = 'Published',
        Attendee_Count__c = 0
    ),
    new Event__c(
        Name = 'Tech Summit 2027',
        Venue__c = venueIds.get('Chennai Trade Centre'),
        Event_Category__c = 'Technology',
        Event_Date__c = Datetime.newInstance(2027, 2, 20, 9, 0, 0),
        Description__c = 'A two-day gathering for cloud, product, and software engineering leaders.',
        Total_Capacity__c = 300,
        Available_Tickets__c = 300,
        Base_Price__c = 220,
        Sales_Target__c = 60000,
        Status__c = 'Published',
        Attendee_Count__c = 0
    ),
    new Event__c(
        Name = 'Music Fest 2027',
        Venue__c = venueIds.get('The Music Academy'),
        Event_Category__c = 'Music',
        Event_Date__c = Datetime.newInstance(2027, 3, 20, 17, 0, 0),
        Description__c = 'An evening of live performances, local artists, and unforgettable sets.',
        Total_Capacity__c = 800,
        Available_Tickets__c = 800,
        Base_Price__c = 120,
        Sales_Target__c = 85000,
        Status__c = 'Published',
        Attendee_Count__c = 0
    ),
    new Event__c(
        Name = 'AI & ML Workshop',
        Venue__c = venueIds.get('Chennai Trade Centre'),
        Event_Category__c = 'Workshop',
        Event_Date__c = Datetime.newInstance(2027, 1, 30, 10, 0, 0),
        Description__c = 'An instructor-led practical workshop on applied AI and machine learning.',
        Total_Capacity__c = 120,
        Available_Tickets__c = 120,
        Base_Price__c = 180,
        Sales_Target__c = 18000,
        Status__c = 'Published',
        Attendee_Count__c = 0
    ),
    new Event__c(
        Name = 'Cloud Computing Summit',
        Venue__c = venueIds.get('Chennai Trade Centre'),
        Event_Category__c = 'Technology',
        Event_Date__c = Datetime.newInstance(2027, 4, 15, 9, 0, 0),
        Description__c = 'A sold-out summit covering cloud architecture, security, and platform operations.',
        Total_Capacity__c = 250,
        Available_Tickets__c = 0,
        Base_Price__c = 200,
        Sales_Target__c = 50000,
        Status__c = 'Sold Out',
        Attendee_Count__c = 0
    )
};
Set<String> eventNames = new Set<String>();
for (Event__c eventRecord : eventTemplates) {
    eventNames.add(eventRecord.Name);
}
Map<String, Event__c> eventsByName = new Map<String, Event__c>();
for (Event__c eventRecord : [
    SELECT Id, Name
    FROM Event__c
    WHERE Name IN :eventNames
]) {
    eventsByName.put(eventRecord.Name, eventRecord);
}
List<Event__c> eventTemplatesToInsert = new List<Event__c>();
for (Event__c eventRecord : eventTemplates) {
    Event__c existingEvent = eventsByName.get(eventRecord.Name);
    if (existingEvent != null) {
        eventRecord.Id = existingEvent.Id;
    } else {
        eventTemplatesToInsert.add(eventRecord);
    }
}
if (!eventTemplatesToInsert.isEmpty()) {
    insert eventTemplatesToInsert;
}
eventsByName.clear();
for (Event__c eventRecord : eventTemplates) {
    eventsByName.put(eventRecord.Name, eventRecord);
}

List<Ticket_Type__c> tierTemplates = new List<Ticket_Type__c>{
    new Ticket_Type__c(Name = 'Early Bird', Event__c = eventsByName.get('DEVWorld 2026').Id, Price__c = 120, Total_Quantity__c = 100, Available_Quantity__c = 100),
    new Ticket_Type__c(Name = 'General', Event__c = eventsByName.get('DEVWorld 2026').Id, Price__c = 150, Total_Quantity__c = 350, Available_Quantity__c = 350),
    new Ticket_Type__c(Name = 'VIP', Event__c = eventsByName.get('DEVWorld 2026').Id, Price__c = 300, Total_Quantity__c = 50, Available_Quantity__c = 50),
    new Ticket_Type__c(Name = 'Early Bird', Event__c = eventsByName.get('Tech Summit 2027').Id, Price__c = 180, Total_Quantity__c = 60, Available_Quantity__c = 60),
    new Ticket_Type__c(Name = 'General', Event__c = eventsByName.get('Tech Summit 2027').Id, Price__c = 220, Total_Quantity__c = 200, Available_Quantity__c = 200),
    new Ticket_Type__c(Name = 'VIP', Event__c = eventsByName.get('Tech Summit 2027').Id, Price__c = 450, Total_Quantity__c = 40, Available_Quantity__c = 40),
    new Ticket_Type__c(Name = 'Early Bird', Event__c = eventsByName.get('Music Fest 2027').Id, Price__c = 90, Total_Quantity__c = 200, Available_Quantity__c = 200),
    new Ticket_Type__c(Name = 'General', Event__c = eventsByName.get('Music Fest 2027').Id, Price__c = 120, Total_Quantity__c = 500, Available_Quantity__c = 500),
    new Ticket_Type__c(Name = 'VIP', Event__c = eventsByName.get('Music Fest 2027').Id, Price__c = 280, Total_Quantity__c = 100, Available_Quantity__c = 100),
    new Ticket_Type__c(Name = 'Early Bird', Event__c = eventsByName.get('AI & ML Workshop').Id, Price__c = 140, Total_Quantity__c = 20, Available_Quantity__c = 20),
    new Ticket_Type__c(Name = 'General', Event__c = eventsByName.get('AI & ML Workshop').Id, Price__c = 180, Total_Quantity__c = 80, Available_Quantity__c = 80),
    new Ticket_Type__c(Name = 'VIP', Event__c = eventsByName.get('AI & ML Workshop').Id, Price__c = 300, Total_Quantity__c = 20, Available_Quantity__c = 20),
    new Ticket_Type__c(Name = 'Early Bird', Event__c = eventsByName.get('Cloud Computing Summit').Id, Price__c = 160, Total_Quantity__c = 50, Available_Quantity__c = 0),
    new Ticket_Type__c(Name = 'General', Event__c = eventsByName.get('Cloud Computing Summit').Id, Price__c = 200, Total_Quantity__c = 160, Available_Quantity__c = 0),
    new Ticket_Type__c(Name = 'VIP', Event__c = eventsByName.get('Cloud Computing Summit').Id, Price__c = 400, Total_Quantity__c = 40, Available_Quantity__c = 0)
};
Set<Id> eventIds = new Set<Id>();
for (Event__c eventRecord : eventTemplates) {
    eventIds.add(eventRecord.Id);
}
Map<String, Ticket_Type__c> tiersByKey = new Map<String, Ticket_Type__c>();
for (Ticket_Type__c tier : [
    SELECT Id, Name, Event__c
    FROM Ticket_Type__c
    WHERE Event__c IN :eventIds
]) {
    tiersByKey.put(String.valueOf(tier.Event__c) + '|' + tier.Name, tier);
}
List<Ticket_Type__c> tiersToInsert = new List<Ticket_Type__c>();
for (Ticket_Type__c tier : tierTemplates) {
    Ticket_Type__c existingTier = tiersByKey.get(String.valueOf(tier.Event__c) + '|' + tier.Name);
    if (existingTier != null) {
        tier.Id = existingTier.Id;
    } else {
        tiersToInsert.add(tier);
    }
}
if (!tiersToInsert.isEmpty()) {
    insert tiersToInsert;
}
tiersByKey.clear();
for (Ticket_Type__c tier : [
    SELECT Id, Name, Event__c, Available_Quantity__c
    FROM Ticket_Type__c
    WHERE Event__c IN :eventIds
]) {
    tiersByKey.put(String.valueOf(tier.Event__c) + '|' + tier.Name, tier);
}

List<Attendee__c> attendeeTemplates = new List<Attendee__c>{
    new Attendee__c(Name = 'Maya Raman', Email__c = 'maya.raman.demo@example.com', Phone__c = '+91 98400 10001', Preferred_Category__c = 'Technology', Preferred_City__c = 'Chennai', Max_Budget__c = 350, Past_Bookings_Count__c = 3, Past_No_Shows_Count__c = 0),
    new Attendee__c(Name = 'Arjun Nair', Email__c = 'arjun.nair.demo@example.com', Phone__c = '+91 98400 10002', Preferred_Category__c = 'Technology', Preferred_City__c = 'Chennai', Max_Budget__c = 500, Past_Bookings_Count__c = 5, Past_No_Shows_Count__c = 1),
    new Attendee__c(Name = 'Nila Joseph', Email__c = 'nila.joseph.demo@example.com', Phone__c = '+91 98400 10003', Preferred_Category__c = 'Music', Preferred_City__c = 'Chennai', Max_Budget__c = 250, Past_Bookings_Count__c = 2, Past_No_Shows_Count__c = 0),
    new Attendee__c(Name = 'Karthik Iyer', Email__c = 'karthik.iyer.demo@example.com', Phone__c = '+91 98400 10004', Preferred_Category__c = 'Workshop', Preferred_City__c = 'Chennai', Max_Budget__c = 200, Past_Bookings_Count__c = 1, Past_No_Shows_Count__c = 0),
    new Attendee__c(Name = 'Sara Thomas', Email__c = 'sara.thomas.demo@example.com', Phone__c = '+91 98400 10005', Preferred_Category__c = 'Business', Preferred_City__c = 'Chennai', Max_Budget__c = 400, Past_Bookings_Count__c = 4, Past_No_Shows_Count__c = 2)
};
Set<String> attendeeEmails = new Set<String>();
for (Attendee__c attendee : attendeeTemplates) {
    attendeeEmails.add(attendee.Email__c);
}
Map<String, Attendee__c> attendeesByEmail = new Map<String, Attendee__c>();
for (Attendee__c attendee : [
    SELECT Id, Email__c
    FROM Attendee__c
    WHERE Email__c IN :attendeeEmails
]) {
    attendeesByEmail.put(attendee.Email__c, attendee);
}
for (Attendee__c attendee : attendeeTemplates) {
    Attendee__c existingAttendee = attendeesByEmail.get(attendee.Email__c);
    if (existingAttendee != null) {
        attendee.Id = existingAttendee.Id;
    }
}
upsert attendeeTemplates;
attendeesByEmail.clear();
for (Attendee__c attendee : attendeeTemplates) {
    attendeesByEmail.put(attendee.Email__c, attendee);
}

List<Booking__c> bookingTemplates = new List<Booking__c>{
    new Booking__c(Booking_Reference__c = 'EPZ-DEMO-BK-00001', Event__c = eventsByName.get('DEVWorld 2026').Id, Attendee__c = attendeesByEmail.get('maya.raman.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(eventsByName.get('DEVWorld 2026').Id) + '|General').Id, Quantity__c = 2, Total_Amount__c = 300, Booking_Status__c = 'Confirmed', Reminder_Confirmed__c = true),
    new Booking__c(Booking_Reference__c = 'EPZ-DEMO-BK-00002', Event__c = eventsByName.get('Tech Summit 2027').Id, Attendee__c = attendeesByEmail.get('arjun.nair.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(eventsByName.get('Tech Summit 2027').Id) + '|VIP').Id, Quantity__c = 1, Total_Amount__c = 450, Booking_Status__c = 'Confirmed', Reminder_Confirmed__c = true),
    new Booking__c(Booking_Reference__c = 'EPZ-DEMO-BK-00003', Event__c = eventsByName.get('Music Fest 2027').Id, Attendee__c = attendeesByEmail.get('nila.joseph.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(eventsByName.get('Music Fest 2027').Id) + '|General').Id, Quantity__c = 2, Total_Amount__c = 240, Booking_Status__c = 'Confirmed', Reminder_Confirmed__c = true),
    new Booking__c(Booking_Reference__c = 'EPZ-DEMO-BK-00004', Event__c = eventsByName.get('AI & ML Workshop').Id, Attendee__c = attendeesByEmail.get('karthik.iyer.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(eventsByName.get('AI & ML Workshop').Id) + '|General').Id, Quantity__c = 1, Total_Amount__c = 180, Booking_Status__c = 'Confirmed', Reminder_Confirmed__c = true),
    new Booking__c(Booking_Reference__c = 'EPZ-DEMO-BK-00005', Event__c = eventsByName.get('DEVWorld 2026').Id, Attendee__c = attendeesByEmail.get('sara.thomas.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(eventsByName.get('DEVWorld 2026').Id) + '|Early Bird').Id, Quantity__c = 1, Total_Amount__c = 120, Booking_Status__c = 'Confirmed', Reminder_Confirmed__c = false),
    new Booking__c(Booking_Reference__c = 'EPZ-DEMO-BK-00006', Event__c = eventsByName.get('Music Fest 2027').Id, Attendee__c = attendeesByEmail.get('maya.raman.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(eventsByName.get('Music Fest 2027').Id) + '|VIP').Id, Quantity__c = 1, Total_Amount__c = 280, Booking_Status__c = 'Pending', Reminder_Confirmed__c = false),
    new Booking__c(Booking_Reference__c = 'EPZ-DEMO-BK-00007', Event__c = eventsByName.get('AI & ML Workshop').Id, Attendee__c = attendeesByEmail.get('arjun.nair.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(eventsByName.get('AI & ML Workshop').Id) + '|Early Bird').Id, Quantity__c = 1, Total_Amount__c = 140, Booking_Status__c = 'Cancelled', Reminder_Confirmed__c = true),
    new Booking__c(Booking_Reference__c = 'EPZ-DEMO-BK-00008', Event__c = eventsByName.get('Tech Summit 2027').Id, Attendee__c = attendeesByEmail.get('nila.joseph.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(eventsByName.get('Tech Summit 2027').Id) + '|General').Id, Quantity__c = 1, Total_Amount__c = 220, Booking_Status__c = 'Cancelled', Reminder_Confirmed__c = true)
};
Set<String> bookingReferences = new Set<String>();
for (Booking__c booking : bookingTemplates) {
    bookingReferences.add(booking.Booking_Reference__c);
}
Set<String> existingBookingReferences = new Set<String>();
for (Booking__c booking : [
    SELECT Id, Booking_Reference__c
    FROM Booking__c
    WHERE Booking_Reference__c IN :bookingReferences
]) {
    existingBookingReferences.add(booking.Booking_Reference__c);
}
List<Booking__c> bookingsToInsert = new List<Booking__c>();
for (Booking__c booking : bookingTemplates) {
    if (!existingBookingReferences.contains(booking.Booking_Reference__c)) {
        bookingsToInsert.add(booking);
    }
}
if (!bookingsToInsert.isEmpty()) {
    insert bookingsToInsert;
}
Map<String, Booking__c> bookingsByReference = new Map<String, Booking__c>();
for (Booking__c booking : [
    SELECT Id, Booking_Reference__c, Event__c, Attendee__c, Booking_Status__c
    FROM Booking__c
    WHERE Booking_Reference__c IN :bookingReferences
]) {
    bookingsByReference.put(booking.Booking_Reference__c, booking);
}

List<Payment__c> paymentTemplates = new List<Payment__c>{
    new Payment__c(Booking__c = bookingsByReference.get('EPZ-DEMO-BK-00001').Id, Amount__c = 300, Payment_Status__c = 'Success', Payment_Method__c = 'UPI', Transaction_Id__c = 'EPZ-DEMO-TXN-00001'),
    new Payment__c(Booking__c = bookingsByReference.get('EPZ-DEMO-BK-00002').Id, Amount__c = 450, Payment_Status__c = 'Success', Payment_Method__c = 'Card', Transaction_Id__c = 'EPZ-DEMO-TXN-00002'),
    new Payment__c(Booking__c = bookingsByReference.get('EPZ-DEMO-BK-00003').Id, Amount__c = 240, Payment_Status__c = 'Success', Payment_Method__c = 'UPI', Transaction_Id__c = 'EPZ-DEMO-TXN-00003'),
    new Payment__c(Booking__c = bookingsByReference.get('EPZ-DEMO-BK-00004').Id, Amount__c = 180, Payment_Status__c = 'Success', Payment_Method__c = 'NetBanking', Transaction_Id__c = 'EPZ-DEMO-TXN-00004'),
    new Payment__c(Booking__c = bookingsByReference.get('EPZ-DEMO-BK-00005').Id, Amount__c = 120, Payment_Status__c = 'Success', Payment_Method__c = 'Card', Transaction_Id__c = 'EPZ-DEMO-TXN-00005'),
    new Payment__c(Booking__c = bookingsByReference.get('EPZ-DEMO-BK-00006').Id, Amount__c = 280, Payment_Status__c = 'Pending', Payment_Method__c = 'UPI', Transaction_Id__c = 'EPZ-DEMO-TXN-00006'),
    new Payment__c(Booking__c = bookingsByReference.get('EPZ-DEMO-BK-00007').Id, Amount__c = 140, Payment_Status__c = 'Failed', Payment_Method__c = 'Card', Transaction_Id__c = 'EPZ-DEMO-TXN-00007'),
    new Payment__c(Booking__c = bookingsByReference.get('EPZ-DEMO-BK-00008').Id, Amount__c = 220, Payment_Status__c = 'Refunded', Payment_Method__c = 'NetBanking', Transaction_Id__c = 'EPZ-DEMO-TXN-00008')
};
Set<String> transactionIds = new Set<String>();
for (Payment__c payment : paymentTemplates) {
    transactionIds.add(payment.Transaction_Id__c);
}
Set<String> existingTransactionIds = new Set<String>();
for (Payment__c payment : [
    SELECT Transaction_Id__c
    FROM Payment__c
    WHERE Transaction_Id__c IN :transactionIds
]) {
    existingTransactionIds.add(payment.Transaction_Id__c);
}
List<Payment__c> paymentsToInsert = new List<Payment__c>();
for (Payment__c payment : paymentTemplates) {
    if (!existingTransactionIds.contains(payment.Transaction_Id__c)) {
        paymentsToInsert.add(payment);
    }
}
if (!paymentsToInsert.isEmpty()) {
    insert paymentsToInsert;
}

List<Ticket__c> ticketTemplates = new List<Ticket__c>();
for (Integer indexValue = 1; indexValue <= 5; indexValue++) {
    String suffix = String.valueOf(indexValue);
    while (suffix.length() < 5) {
        suffix = '0' + suffix;
    }
    String reference = 'EPZ-DEMO-BK-' + suffix;
    Booking__c booking = bookingsByReference.get(reference);
    ticketTemplates.add(new Ticket__c(
        Booking__c = booking.Id,
        Event__c = booking.Event__c,
        Attendee__c = booking.Attendee__c,
        QR_Token__c = 'EPZ-2026-' + suffix,
        Check_In_Status__c = 'Not Checked In'
    ));
}
Set<String> qrTokens = new Set<String>();
for (Ticket__c ticket : ticketTemplates) {
    qrTokens.add(ticket.QR_Token__c);
}
Set<String> existingQrTokens = new Set<String>();
for (Ticket__c ticket : [
    SELECT QR_Token__c
    FROM Ticket__c
    WHERE QR_Token__c IN :qrTokens
]) {
    existingQrTokens.add(ticket.QR_Token__c);
}
List<Ticket__c> ticketsToInsert = new List<Ticket__c>();
for (Ticket__c ticket : ticketTemplates) {
    if (!existingQrTokens.contains(ticket.QR_Token__c)) {
        ticketsToInsert.add(ticket);
    }
}
if (!ticketsToInsert.isEmpty()) {
    insert ticketsToInsert;
}

Event__c soldOutEvent = eventsByName.get('Cloud Computing Summit');
List<Ticket_Type__c> soldOutTiers = new List<Ticket_Type__c>();
for (Ticket_Type__c tier : tierTemplates) {
    if (tier.Event__c == soldOutEvent.Id) {
        soldOutTiers.add(new Ticket_Type__c(
            Id = tiersByKey.get(String.valueOf(soldOutEvent.Id) + '|' + tier.Name).Id,
            Available_Quantity__c = 0
        ));
    }
}
if (!soldOutTiers.isEmpty()) {
    update soldOutTiers;
}
update new Event__c(
    Id = soldOutEvent.Id,
    Status__c = 'Sold Out',
    Available_Tickets__c = 0
);

List<Waitlist__c> waitlistTemplates = new List<Waitlist__c>{
    new Waitlist__c(Event__c = soldOutEvent.Id, Attendee__c = attendeesByEmail.get('maya.raman.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(soldOutEvent.Id) + '|General').Id, Queue_Position__c = 1, Status__c = 'Offered', Offer_Expiry__c = System.now().addHours(2)),
    new Waitlist__c(Event__c = soldOutEvent.Id, Attendee__c = attendeesByEmail.get('arjun.nair.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(soldOutEvent.Id) + '|General').Id, Queue_Position__c = 2, Status__c = 'Waiting'),
    new Waitlist__c(Event__c = soldOutEvent.Id, Attendee__c = attendeesByEmail.get('nila.joseph.demo@example.com').Id, Ticket_Type__c = tiersByKey.get(String.valueOf(soldOutEvent.Id) + '|VIP').Id, Queue_Position__c = 1, Status__c = 'Waiting')
};
Set<Id> waitlistAttendeeIds = new Set<Id>();
for (Waitlist__c entry : waitlistTemplates) {
    waitlistAttendeeIds.add(entry.Attendee__c);
}
Set<String> existingWaitlistKeys = new Set<String>();
for (Waitlist__c entry : [
    SELECT Event__c, Attendee__c, Ticket_Type__c
    FROM Waitlist__c
    WHERE Event__c = :soldOutEvent.Id
        AND Attendee__c IN :waitlistAttendeeIds
]) {
    existingWaitlistKeys.add(
        String.valueOf(entry.Event__c) + '|' +
        String.valueOf(entry.Attendee__c) + '|' +
        String.valueOf(entry.Ticket_Type__c)
    );
}
List<Waitlist__c> waitlistToInsert = new List<Waitlist__c>();
for (Waitlist__c entry : waitlistTemplates) {
    String entryKey = String.valueOf(entry.Event__c) + '|' +
        String.valueOf(entry.Attendee__c) + '|' +
        String.valueOf(entry.Ticket_Type__c);
    if (!existingWaitlistKeys.contains(entryKey)) {
        waitlistToInsert.add(entry);
    }
}
if (!waitlistToInsert.isEmpty()) {
    insert waitlistToInsert;
}

List<Event_Expense__c> expenseTemplates = new List<Event_Expense__c>{
    new Event_Expense__c(Name = 'Venue hire - DEVWorld', Event__c = eventsByName.get('DEVWorld 2026').Id, Category__c = 'Venue', Amount__c = 8000),
    new Event_Expense__c(Name = 'Production - Tech Summit', Event__c = eventsByName.get('Tech Summit 2027').Id, Category__c = 'Tech/AV', Amount__c = 12000),
    new Event_Expense__c(Name = 'Stage and sound - Music Fest', Event__c = eventsByName.get('Music Fest 2027').Id, Category__c = 'Tech/AV', Amount__c = 22000),
    new Event_Expense__c(Name = 'Materials - AI Workshop', Event__c = eventsByName.get('AI & ML Workshop').Id, Category__c = 'Catering', Amount__c = 3500),
    new Event_Expense__c(Name = 'Venue and connectivity - Cloud Summit', Event__c = soldOutEvent.Id, Category__c = 'Venue', Amount__c = 15000)
};
Set<String> expenseNames = new Set<String>();
for (Event_Expense__c expense : expenseTemplates) {
    expenseNames.add(expense.Name);
}
Set<String> existingExpenseKeys = new Set<String>();
for (Event_Expense__c expense : [
    SELECT Name, Event__c
    FROM Event_Expense__c
    WHERE Event__c IN :eventIds
        AND Name IN :expenseNames
]) {
    existingExpenseKeys.add(String.valueOf(expense.Event__c) + '|' + expense.Name);
}
List<Event_Expense__c> expensesToInsert = new List<Event_Expense__c>();
for (Event_Expense__c expense : expenseTemplates) {
    String expenseKey = String.valueOf(expense.Event__c) + '|' + expense.Name;
    if (!existingExpenseKeys.contains(expenseKey)) {
        expensesToInsert.add(expense);
    }
}
if (!expensesToInsert.isEmpty()) {
    insert expensesToInsert;
}

List<Feedback__c> feedbackTemplates = new List<Feedback__c>{
    new Feedback__c(Event__c = eventsByName.get('DEVWorld 2026').Id, Attendee__c = attendeesByEmail.get('maya.raman.demo@example.com').Id, Rating__c = 5, Sentiment__c = 'Positive', Comments__c = 'Excellent sessions and a welcoming developer community.'),
    new Feedback__c(Event__c = eventsByName.get('Tech Summit 2027').Id, Attendee__c = attendeesByEmail.get('arjun.nair.demo@example.com').Id, Rating__c = 4, Sentiment__c = 'Positive', Comments__c = 'Strong speaker lineup and practical takeaways.'),
    new Feedback__c(Event__c = eventsByName.get('Music Fest 2027').Id, Attendee__c = attendeesByEmail.get('nila.joseph.demo@example.com').Id, Rating__c = 5, Sentiment__c = 'Positive', Comments__c = 'Great sound, excellent artists, and a lovely venue.'),
    new Feedback__c(Event__c = eventsByName.get('AI & ML Workshop').Id, Attendee__c = attendeesByEmail.get('karthik.iyer.demo@example.com').Id, Rating__c = 3, Sentiment__c = 'Neutral', Comments__c = 'Useful material; a little more time for the lab would help.')
};
Set<Id> feedbackEventIds = new Set<Id>();
Set<Id> feedbackAttendeeIds = new Set<Id>();
for (Feedback__c feedback : feedbackTemplates) {
    feedbackEventIds.add(feedback.Event__c);
    feedbackAttendeeIds.add(feedback.Attendee__c);
}
Set<String> existingFeedbackKeys = new Set<String>();
for (Feedback__c feedback : [
    SELECT Event__c, Attendee__c
    FROM Feedback__c
    WHERE Event__c IN :feedbackEventIds
        AND Attendee__c IN :feedbackAttendeeIds
]) {
    existingFeedbackKeys.add(String.valueOf(feedback.Event__c) + '|' + String.valueOf(feedback.Attendee__c));
}
List<Feedback__c> feedbackToInsert = new List<Feedback__c>();
for (Feedback__c feedback : feedbackTemplates) {
    String feedbackKey = String.valueOf(feedback.Event__c) + '|' + String.valueOf(feedback.Attendee__c);
    if (!existingFeedbackKeys.contains(feedbackKey)) {
        feedbackToInsert.add(feedback);
    }
}
if (!feedbackToInsert.isEmpty()) {
    insert feedbackToInsert;
}

System.debug(LoggingLevel.INFO,
    'EpicEventz demo seed complete. Venues: ' + venueTemplates.size() +
    ', events: ' + eventTemplates.size() +
    ', ticket tiers: ' + tierTemplates.size() +
    ', attendees: ' + attendeeTemplates.size() +
    ', new bookings: ' + bookingsToInsert.size() +
    ', new tickets: ' + ticketsToInsert.size() +
    ', new payments: ' + paymentsToInsert.size() +
    ', new waitlist entries: ' + waitlistToInsert.size() +
    ', new expenses: ' + expensesToInsert.size() +
    ', new feedback records: ' + feedbackToInsert.size()
);
