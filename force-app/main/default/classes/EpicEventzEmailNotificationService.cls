public without sharing class EpicEventzEmailNotificationService {
    private static final String BOOKING_CONFIRMED = 'BOOKING_CONFIRMED';
    private static final String BOOKING_CANCELLED = 'BOOKING_CANCELLED';
    private static final String BOOKING_REMINDER = 'BOOKING_REMINDER';
    private static final String WAITLIST_OFFERED = 'WAITLIST_OFFERED';
    private static final String TICKET_CONFIRMED = 'TICKET_CONFIRMED';
    private static final String HIGH_RISK_ATTENDANCE = 'HIGH_RISK_ATTENDANCE';
    private static final String POST_EVENT_FEEDBACK = 'POST_EVENT_FEEDBACK';
    private static final String LOW_TICKET_INVENTORY = 'LOW_TICKET_INVENTORY';

    public class NotificationException extends Exception {}

    public class NotificationRequest {
        @InvocableVariable(required=true)
        public Id recordId;

        @InvocableVariable(required=true)
        public String notificationType;
    }

    @InvocableMethod(
        label='Send EpicEventz Lifecycle Email'
        description='Send booking, event reminder, or waitlist offer email notifications.'
    )
    public static void sendLifecycleEmails(List<NotificationRequest> requests) {
        if (requests == null || requests.isEmpty()) {
            return;
        }

        Set<Id> bookingIds = new Set<Id>();
        Set<Id> waitlistIds = new Set<Id>();
        Set<Id> ticketIds = new Set<Id>();
        Set<Id> eventIds = new Set<Id>();
        Set<Id> cancelledBookingIds = new Set<Id>();
        Set<Id> bookingsNeedingTickets = new Set<Id>();
        for (NotificationRequest request : requests) {
            if (request == null || request.recordId == null ||
                String.isBlank(request.notificationType)) {
                throw new NotificationException('A record ID and notification type are required.');
            }
            if (request.notificationType == WAITLIST_OFFERED) {
                waitlistIds.add(request.recordId);
            } else if (request.notificationType == TICKET_CONFIRMED ||
                request.notificationType == POST_EVENT_FEEDBACK) {
                ticketIds.add(request.recordId);
            } else if (request.notificationType == LOW_TICKET_INVENTORY) {
                eventIds.add(request.recordId);
            } else if (request.notificationType == BOOKING_CONFIRMED ||
                request.notificationType == BOOKING_CANCELLED ||
                request.notificationType == BOOKING_REMINDER ||
                request.notificationType == HIGH_RISK_ATTENDANCE) {
                bookingIds.add(request.recordId);
                if (request.notificationType == BOOKING_CANCELLED) {
                    cancelledBookingIds.add(request.recordId);
                }
                if (request.notificationType == BOOKING_CONFIRMED ||
                    request.notificationType == BOOKING_REMINDER) {
                    bookingsNeedingTickets.add(request.recordId);
                }
            } else {
                throw new NotificationException('Unsupported EpicEventz notification type.');
            }
        }

        Map<Id, Ticket__c> ticketsById = new Map<Id, Ticket__c>();
        Set<Id> ticketBookingIds = new Set<Id>();
        if (!ticketIds.isEmpty()) {
            ticketsById = new Map<Id, Ticket__c>([
                SELECT Id, Booking__c, Check_In_Status__c, Attendee__r.Name,
                    Attendee__r.Email__c, Event__r.Name, Event__r.Event_Date__c,
                    Event__r.Description__c, Event__r.Event_Category__c,
                    Event__r.Venue__r.Name, Event__r.Venue__r.Address__c,
                    Event__r.Venue__r.City__c, QR_Token__c
                FROM Ticket__c
                WHERE Id IN :ticketIds
            ]);
            for (Ticket__c ticket : ticketsById.values()) {
                if (ticket.Booking__c != null) {
                    ticketBookingIds.add(ticket.Booking__c);
                }
            }
        }
        bookingIds.addAll(ticketBookingIds);
        bookingsNeedingTickets.addAll(ticketBookingIds);

        Map<Id, Booking__c> bookingsById = new Map<Id, Booking__c>();
        if (!bookingIds.isEmpty()) {
            bookingsById = new Map<Id, Booking__c>([
                SELECT Id, Booking_Status__c, Booking_Reference__c, Total_Amount__c,
                    Risk_Level__c, Booking_Confirmation_Email_Sent__c, Attendee__c,
                    Attendee__r.Name, Attendee__r.Email__c, Event__r.Name,
                    Event__r.Event_Date__c, Event__r.Venue__r.Name,
                    Event__r.Venue__r.Address__c, Event__r.Venue__r.City__c,
                    Event__r.Description__c, Event__r.Event_Category__c
                FROM Booking__c
                WHERE Id IN :bookingIds
                FOR UPDATE
            ]);
        }

        Map<Id, List<String>> ticketTokensByBooking = new Map<Id, List<String>>();
        if (!bookingsNeedingTickets.isEmpty()) {
            for (Ticket__c ticket : [
                SELECT Booking__c, QR_Token__c
                FROM Ticket__c
                WHERE Booking__c IN :bookingsNeedingTickets
                ORDER BY CreatedDate ASC
            ]) {
                if (String.isBlank(ticket.QR_Token__c)) {
                    continue;
                }
                if (!ticketTokensByBooking.containsKey(ticket.Booking__c)) {
                    ticketTokensByBooking.put(ticket.Booking__c, new List<String>());
                }
                ticketTokensByBooking.get(ticket.Booking__c).add(ticket.QR_Token__c);
            }
        }

        Map<Id, Decimal> refundsByBooking = new Map<Id, Decimal>();
        if (!cancelledBookingIds.isEmpty()) {
            for (Payment__c payment : [
                SELECT Booking__c, Amount__c, Payment_Status__c
                FROM Payment__c
                WHERE Booking__c IN :cancelledBookingIds
            ]) {
                if (payment.Payment_Status__c == 'Refunded') {
                    Decimal refund = payment.Amount__c == null ? 0 : payment.Amount__c;
                    refundsByBooking.put(
                        payment.Booking__c,
                        (refundsByBooking.containsKey(payment.Booking__c)
                            ? refundsByBooking.get(payment.Booking__c)
                            : 0) + refund
                    );
                }
            }
        }

        Map<Id, Waitlist__c> waitlistsById = new Map<Id, Waitlist__c>();
        if (!waitlistIds.isEmpty()) {
            waitlistsById = new Map<Id, Waitlist__c>([
                SELECT Id, Status__c, Offer_Expiry__c, Queue_Position__c,
                    Attendee__r.Name, Attendee__r.Email__c, Event__r.Name,
                    Event__r.Event_Date__c, Event__r.Venue__r.Name,
                    Event__r.Venue__r.Address__c, Event__r.Venue__r.City__c,
                    Ticket_Type__r.Name
                FROM Waitlist__c
                WHERE Id IN :waitlistIds
            ]);
        }

        Map<Id, Event__c> eventsById = new Map<Id, Event__c>();
        if (!eventIds.isEmpty()) {
            eventsById = new Map<Id, Event__c>([
                SELECT Id, Name, OwnerId, Available_Tickets__c, Status__c
                FROM Event__c
                WHERE Id IN :eventIds
            ]);
        }

        List<Messaging.SingleEmailMessage> messages = new List<Messaging.SingleEmailMessage>();
        Map<Integer, Booking__c> confirmationMessageBookings = new Map<Integer, Booking__c>();
        Set<Id> confirmationBookingsInRequest = new Set<Id>();
        for (NotificationRequest request : requests) {
            if (request.notificationType == WAITLIST_OFFERED) {
                messages.add(buildWaitlistOffer(waitlistsById.get(request.recordId)));
            } else if (request.notificationType == LOW_TICKET_INVENTORY) {
                messages.add(buildLowInventoryAlert(eventsById.get(request.recordId)));
            } else if (request.notificationType == POST_EVENT_FEEDBACK) {
                messages.add(buildFeedbackRequest(ticketsById.get(request.recordId)));
            } else if (request.notificationType == TICKET_CONFIRMED) {
                Ticket__c ticket = ticketsById.get(request.recordId);
                Booking__c booking = ticket == null
                    ? null
                    : bookingsById.get(ticket.Booking__c);
                if (shouldSendConfirmation(booking, ticketTokensByBooking.get(ticket == null ? null : ticket.Booking__c),
                    confirmationBookingsInRequest)) {
                    confirmationMessageBookings.put(messages.size(), booking);
                    messages.add(buildBookingConfirmation(
                        booking,
                        ticketTokensByBooking.get(booking.Id)
                    ));
                }
            } else {
                Booking__c booking = bookingsById.get(request.recordId);
                if (request.notificationType == BOOKING_CONFIRMED) {
                    if (shouldSendConfirmation(
                        booking,
                        ticketTokensByBooking.get(request.recordId),
                        confirmationBookingsInRequest
                    )) {
                        confirmationMessageBookings.put(messages.size(), booking);
                        messages.add(buildBookingConfirmation(
                            booking,
                            ticketTokensByBooking.get(request.recordId)
                        ));
                    }
                } else if (request.notificationType == BOOKING_CANCELLED) {
                    messages.add(buildBookingCancellation(
                        booking,
                        refundsByBooking.get(request.recordId)
                    ));
                } else if (request.notificationType == HIGH_RISK_ATTENDANCE) {
                    messages.add(buildHighRiskFollowUp(booking));
                } else {
                    messages.add(buildEventReminder(
                        booking,
                        ticketTokensByBooking.get(request.recordId)
                    ));
                }
            }
        }

        if (messages.isEmpty()) {
            return;
        }
        Messaging.SendEmailResult[] results = Messaging.sendEmail(messages, false);
        List<String> errors = new List<String>();
        List<Booking__c> successfullySentBookings = new List<Booking__c>();
        for (Integer index = 0; index < results.size(); index++) {
            if (confirmationMessageBookings.containsKey(index)) {
                if (results[index].isSuccess()) {
                    successfullySentBookings.add(confirmationMessageBookings.get(index));
                }
            }
        }
        for (Integer index = 0; index < results.size(); index++) {
            if (!results[index].isSuccess()) {
                for (Messaging.SendEmailError emailError : results[index].getErrors()) {
                    errors.add(emailError.getMessage());
                }
            }
        }
        if (!errors.isEmpty()) {
            throw new NotificationException(
                'One or more EpicEventz emails could not be sent: ' + String.join(errors, '; ')
            );
        }
        for (Booking__c booking : successfullySentBookings) {
            booking.Booking_Confirmation_Email_Sent__c = true;
        }
        if (!successfullySentBookings.isEmpty()) {
            update successfullySentBookings;
        }
    }

    private static Boolean shouldSendConfirmation(
        Booking__c booking,
        List<String> ticketTokens,
        Set<Id> confirmationBookingsInRequest
    ) {
        if (booking == null || booking.Booking_Status__c != 'Confirmed' ||
            booking.Booking_Confirmation_Email_Sent__c == true ||
            confirmationBookingsInRequest.contains(booking.Id) ||
            ticketTokens == null || ticketTokens.isEmpty()) {
            return false;
        }
        confirmationBookingsInRequest.add(booking.Id);
        return true;
    }

    private static Messaging.SingleEmailMessage buildBookingConfirmation(
        Booking__c booking,
        List<String> ticketTokens
    ) {
        validateBooking(booking, 'Confirmed');
        validateTicketTokens(ticketTokens);
        String venue = venueLabel(booking.Event__r.Venue__r);
        String dateLabel = formatDate(booking.Event__r.Event_Date__c);
        String amount = formatAmount(booking.Total_Amount__c);
        String tokens = String.join(ticketTokens, ', ');
        String html = emailLayout(
            'Your booking is confirmed',
            '<p>Hello ' + escapeHtml(booking.Attendee__r.Name) + ',</p>' +
            '<p>Your place at <strong>' + escapeHtml(booking.Event__r.Name) +
            '</strong> is confirmed.</p>' +
            '<table>' +
            detailRow('Venue', venue) +
            detailRow('Event date and time', dateLabel) +
            detailRow('Booking reference', booking.Booking_Reference__c) +
            detailRow('Total amount paid', amount) +
            detailRow('Gate entry QR token(s)', tokens) +
            '</table>' +
            '<p>Present your QR token at the entrance for check-in.</p>'
        );
        String plain = 'Your booking for ' + booking.Event__r.Name + ' is confirmed. ' +
            'Venue: ' + venue + '. Event date and time: ' + dateLabel + '. Booking reference: ' +
            booking.Booking_Reference__c + '. Total amount paid: ' + amount +
            '. Gate entry QR token(s): ' + tokens + '.';
        return createMessage(
            booking.Attendee__r.Email__c,
            'Booking confirmed: ' + booking.Event__r.Name,
            html,
            plain
        );
    }

    private static Messaging.SingleEmailMessage buildBookingCancellation(
        Booking__c booking,
        Decimal refundedAmount
    ) {
        validateBooking(booking, 'Cancelled');
        String amount = formatAmount(booking.Total_Amount__c);
        String refundMessage = refundedAmount == null
            ? 'No successful payment was recorded for this booking, so no refund is due.'
            : 'Your refund of ' + formatAmount(refundedAmount) +
                ' has been confirmed and will be returned to the original payment method.';
        String html = emailLayout(
            'Your booking has been cancelled',
            '<p>Hello ' + escapeHtml(booking.Attendee__r.Name) + ',</p>' +
            '<p>Your booking for <strong>' + escapeHtml(booking.Event__r.Name) +
            '</strong> has been cancelled.</p>' +
            '<table>' +
            detailRow('Booking reference', booking.Booking_Reference__c) +
            detailRow('Booking amount', amount) +
            '</table>' +
            '<p>' + escapeHtml(refundMessage) + '</p>'
        );
        String plain = 'Your booking for ' + booking.Event__r.Name + ' (' +
            booking.Booking_Reference__c + ') has been cancelled. Booking amount: ' +
            amount + '. ' + refundMessage;
        return createMessage(
            booking.Attendee__r.Email__c,
            'Booking cancelled: ' + booking.Event__r.Name,
            html,
            plain
        );
    }

    private static Messaging.SingleEmailMessage buildEventReminder(
        Booking__c booking,
        List<String> ticketTokens
    ) {
        validateBooking(booking, 'Confirmed');
        validateTicketTokens(ticketTokens);
        String venue = venueLabel(booking.Event__r.Venue__r);
        String dateLabel = formatDate(booking.Event__r.Event_Date__c);
        String tokens = String.join(ticketTokens, ', ');
        String html = emailLayout(
            'Your event is tomorrow',
            '<p>Hello ' + escapeHtml(booking.Attendee__r.Name) + ',</p>' +
            '<p>This is your reminder for <strong>' + escapeHtml(booking.Event__r.Name) +
            '</strong>, coming up in about 24 hours.</p>' +
            '<table>' +
            detailRow('Date and time', dateLabel) +
            detailRow('Venue and directions', venue) +
            detailRow('Booking reference', booking.Booking_Reference__c) +
            detailRow('Entry QR token(s)', tokens) +
            '</table>' +
            '<h3>Check-in instructions</h3>' +
            '<p>Keep this email available, present your QR token at the entrance, and follow venue staff directions. ' +
            'Please arrive early enough to complete check-in.</p>'
        );
        String plain = 'Reminder: ' + booking.Event__r.Name + ' is on ' + dateLabel +
            ' at ' + venue + '. Booking reference: ' + booking.Booking_Reference__c +
            '. Entry QR token(s): ' + tokens +
            '. Present your QR token at the entrance and follow venue staff check-in directions.';
        return createMessage(
            booking.Attendee__r.Email__c,
            'Event reminder and entry pass: ' + booking.Event__r.Name,
            html,
            plain
        );
    }

    private static Messaging.SingleEmailMessage buildHighRiskFollowUp(Booking__c booking) {
        if (booking == null || booking.Booking_Status__c != 'Confirmed' ||
            booking.Risk_Level__c != 'High') {
            throw new NotificationException(
                'A confirmed high-risk booking is required for attendance follow-up.'
            );
        }
        validateBooking(booking, 'Confirmed');
        String highlights = String.isBlank(booking.Event__r.Description__c)
            ? 'Enjoy a memorable ' + String.valueOf(booking.Event__r.Event_Category__c) +
                ' experience with us.'
            : booking.Event__r.Description__c;
        String html = emailLayout(
            'Confirm your seat',
            '<p>Hello ' + escapeHtml(booking.Attendee__r.Name) + ',</p>' +
            '<p>We’re looking forward to seeing you at <strong>' +
            escapeHtml(booking.Event__r.Name) + '</strong>. Please reply to this email or contact ' +
            'the event organizer to confirm that you still plan to attend.</p>' +
            '<table>' +
            detailRow('Event highlights', highlights) +
            detailRow('Date and time', formatDate(booking.Event__r.Event_Date__c)) +
            detailRow('Venue', venueLabel(booking.Event__r.Venue__r)) +
            detailRow('Booking reference', booking.Booking_Reference__c) +
            '</table>' +
            '<p>A quick confirmation helps the organizer prepare and keeps your seat ready.</p>'
        );
        String plain = 'Please confirm your seat for ' + booking.Event__r.Name +
            ' by replying to this email or contacting the event organizer. Highlights: ' +
            highlights + '. Date and time: ' + formatDate(booking.Event__r.Event_Date__c) +
            '. Venue: ' + venueLabel(booking.Event__r.Venue__r) +
            '. Booking reference: ' + booking.Booking_Reference__c + '.';
        return createMessage(
            booking.Attendee__r.Email__c,
            'Confirm your seat: ' + booking.Event__r.Name,
            html,
            plain
        );
    }

    private static Messaging.SingleEmailMessage buildFeedbackRequest(Ticket__c ticket) {
        if (ticket == null || ticket.Check_In_Status__c != 'Checked In' ||
            ticket.Attendee__r == null || ticket.Event__r == null) {
            throw new NotificationException(
                'A checked-in ticket with an attendee and event is required for feedback.'
            );
        }
        validateRecipient(ticket.Attendee__r.Email__c);
        String html = emailLayout(
            'Thank you for attending',
            '<p>Hello ' + escapeHtml(ticket.Attendee__r.Name) + ',</p>' +
            '<p>Thank you for joining us at <strong>' +
            escapeHtml(ticket.Event__r.Name) + '</strong>. We hope you had a great time.</p>' +
            '<p>We’d love to hear what you enjoyed and what we could improve. Please reply to this email ' +
            'with your feedback, or visit My Bookings in EpicEventz to leave a review.</p>' +
            '<p>Your feedback helps us create even better events.</p>'
        );
        String plain = 'Thank you for attending ' + ticket.Event__r.Name +
            '. Please reply to this email with your feedback or visit My Bookings in EpicEventz to leave a review.';
        return createMessage(
            ticket.Attendee__r.Email__c,
            'Thank you for attending ' + ticket.Event__r.Name,
            html,
            plain
        );
    }

    private static Messaging.SingleEmailMessage buildLowInventoryAlert(Event__c eventRecord) {
        if (eventRecord == null || eventRecord.Status__c != 'Published' ||
            eventRecord.Available_Tickets__c == null ||
            eventRecord.Available_Tickets__c > 10) {
            throw new NotificationException(
                'A published event with 10 or fewer available tickets is required for this alert.'
            );
        }

        List<String> recipients = new List<String>();
        if (eventRecord.OwnerId != null &&
            eventRecord.OwnerId.getSObjectType() == User.SObjectType) {
            List<User> owners = [
                SELECT Email
                FROM User
                WHERE Id = :eventRecord.OwnerId
                    AND IsActive = true
                    AND Email != null
                LIMIT 1
            ];
            if (!owners.isEmpty()) {
                recipients.add(owners[0].Email);
            }
        }
        if (recipients.isEmpty()) {
            for (User administrator : [
                SELECT Email
                FROM User
                WHERE IsActive = true
                    AND Profile.Name = 'System Administrator'
                    AND Email != null
                ORDER BY LastName
                LIMIT 10
            ]) {
                recipients.add(administrator.Email);
            }
        }
        if (recipients.isEmpty()) {
            throw new NotificationException(
                'No event owner or active System Administrator email address is available.'
            );
        }

        String inventory = String.valueOf(eventRecord.Available_Tickets__c);
        String html = emailLayout(
            'Low ticket inventory alert',
            '<p>The published event <strong>' + escapeHtml(eventRecord.Name) +
            '</strong> has only <strong>' + escapeHtml(inventory) +
            '</strong> ticket(s) remaining.</p>' +
            '<p>Please review event inventory and prepare for a sell-out.</p>'
        );
        Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
        message.setToAddresses(recipients);
        message.setSubject('Low ticket inventory: ' + eventRecord.Name);
        message.setHtmlBody(html);
        message.setPlainTextBody(
            'The published event ' + eventRecord.Name + ' has only ' + inventory +
            ' ticket(s) remaining. Please review event inventory.'
        );
        message.setSaveAsActivity(false);
        return message;
    }

    private static Messaging.SingleEmailMessage buildWaitlistOffer(Waitlist__c entry) {
        if (entry == null || entry.Status__c != 'Offered') {
            throw new NotificationException('An active waitlist offer is required to send this email.');
        }
        if (entry.Attendee__r == null || entry.Event__r == null ||
            entry.Ticket_Type__r == null || entry.Offer_Expiry__c == null) {
            throw new NotificationException(
                'The waitlist offer attendee, event, ticket type, and expiry are required.'
            );
        }
        validateRecipient(entry.Attendee__r.Email__c);
        String dateLabel = formatDate(entry.Event__r.Event_Date__c);
        String expiryLabel = entry.Offer_Expiry__c.format('EEEE, MMMM d, yyyy h:mm a');
        String html = emailLayout(
            'A spot opened up for you',
            '<p>Hello ' + escapeHtml(entry.Attendee__r.Name) + ',</p>' +
            '<p>A spot has opened up for <strong>' + escapeHtml(entry.Event__r.Name) +
            '</strong>. Your ticket offer expires at <strong>' + escapeHtml(expiryLabel) +
            '</strong>.</p>' +
            '<table>' +
            detailRow('Ticket type', entry.Ticket_Type__r.Name) +
            detailRow('Event date and time', dateLabel) +
            detailRow('Venue', venueLabel(entry.Event__r.Venue__r)) +
            detailRow('Offer expires', expiryLabel) +
            '</table>' +
            '<p>Sign in to EpicEventz and open My Bookings to claim your ticket before the offer expires.</p>'
        );
        String plain = 'A spot opened up for ' + entry.Event__r.Name + '. Ticket type: ' +
            entry.Ticket_Type__r.Name + '. Event date: ' + dateLabel + '. Venue: ' +
            venueLabel(entry.Event__r.Venue__r) + '. Claim your ticket from My Bookings before ' +
            expiryLabel + '.';
        return createMessage(
            entry.Attendee__r.Email__c,
            'A spot opened up: ' + entry.Event__r.Name,
            html,
            plain
        );
    }

    private static Messaging.SingleEmailMessage createMessage(
        String recipient,
        String subject,
        String htmlBody,
        String plainTextBody
    ) {
        validateRecipient(recipient);
        Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
        message.setToAddresses(new List<String>{ recipient });
        message.setSubject(subject);
        message.setHtmlBody(htmlBody);
        message.setPlainTextBody(plainTextBody);
        message.setSaveAsActivity(false);
        return message;
    }

    private static void validateBooking(Booking__c booking, String expectedStatus) {
        if (booking == null || booking.Booking_Status__c != expectedStatus) {
            throw new NotificationException(
                'A booking with status ' + expectedStatus + ' is required to send this email.'
            );
        }
        if (booking.Attendee__r == null || booking.Event__r == null) {
            throw new NotificationException('The booking attendee and event are required.');
        }
        validateRecipient(booking.Attendee__r.Email__c);
    }

    private static void validateTicketTokens(List<String> ticketTokens) {
        if (ticketTokens == null || ticketTokens.isEmpty()) {
            throw new NotificationException(
                'A ticket QR token must exist before a confirmation or reminder email can be sent.'
            );
        }
    }

    private static void validateRecipient(String recipient) {
        if (String.isBlank(recipient)) {
            throw new NotificationException('The attendee does not have an email address.');
        }
    }

    private static String venueLabel(Venue__c venue) {
        if (venue == null) {
            return 'Venue details to be announced';
        }
        List<String> parts = new List<String>();
        if (!String.isBlank(venue.Name)) {
            parts.add(venue.Name);
        }
        if (!String.isBlank(venue.Address__c)) {
            parts.add(venue.Address__c);
        }
        if (!String.isBlank(venue.City__c)) {
            parts.add(venue.City__c);
        }
        return parts.isEmpty() ? 'Venue details to be announced' : String.join(parts, ', ');
    }

    private static String formatDate(Datetime value) {
        return value == null ? 'Date and time to be announced' : value.format('EEEE, MMMM d, yyyy h:mm a');
    }

    private static String formatAmount(Decimal value) {
        return value == null ? '0.00' : value.format();
    }

    private static String detailRow(String label, String value) {
        return '<tr><th style="padding:8px;text-align:left;border-bottom:1px solid #e8ebf3;">' +
            escapeHtml(label) +
            '</th><td style="padding:8px;border-bottom:1px solid #e8ebf3;">' +
            escapeHtml(value) + '</td></tr>';
    }

    private static String emailLayout(String heading, String content) {
        return '<!doctype html><html><body style="margin:0;padding:24px;background:#f6f7fb;' +
            'font-family:Arial,sans-serif;color:#17243b;"><div style="max-width:640px;margin:auto;' +
            'padding:28px;background:#ffffff;border:1px solid #e8ebf3;border-radius:12px;">' +
            '<div style="font-size:12px;font-weight:bold;letter-spacing:2px;color:#6254d9;">EPICEVENTZ</div>' +
            '<h2 style="margin:12px 0 20px;">' + escapeHtml(heading) + '</h2>' +
            content + '</div></body></html>';
    }

    private static String escapeHtml(String value) {
        return value == null ? '' : value.escapeHtml4();
    }
}
