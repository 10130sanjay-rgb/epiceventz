import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getCurrentAttendee from '@salesforce/apex/EpicEventzPortalController.getCurrentAttendee';
import getMyBookings from '@salesforce/apex/EpicEventzPortalController.getMyBookings';
import getMyWaitlistEntries from '@salesforce/apex/EpicEventzPortalController.getMyWaitlistEntries';
import getMyTickets from '@salesforce/apex/EpicEventzPortalController.getMyTickets';
import cancelBooking from '@salesforce/apex/PaymentController.cancelBooking';
import acceptOffer from '@salesforce/apex/WaitlistController.acceptOffer';
import expireOffer from '@salesforce/apex/WaitlistController.expireOffer';
import submitFeedback from '@salesforce/apex/CheckInController.submitFeedback';

const RATINGS = [
    { label: '5 · Unforgettable', value: '5' },
    { label: '4 · Loved it', value: '4' },
    { label: '3 · It was fine', value: '3' },
    { label: '2 · Could be better', value: '2' },
    { label: '1 · Not for me', value: '1' }
];

export default class EpicEventzMyBookings extends LightningElement {
    bookings = [];
    waitlistEntries = [];
    tickets = [];
    loading = false;
    isBusy = false;
    errorMessage;
    showFeedbackModal = false;
    feedbackEventId;
    rating = '5';
    comments = '';
    _attendeeId;
    @api viewMode = 'bookings';

    connectedCallback() {
        if (!this._attendeeId) {
            this.loadData();
        }
    }

    @api
    get attendeeId() { return this._attendeeId; }
    set attendeeId(value) {
        if (this._attendeeId === value) {
            return;
        }
        this._attendeeId = value;
        if (value) {
            this.loadData();
        } else {
            this.bookings = [];
            this.waitlistEntries = [];
            this.tickets = [];
        }
    }

    get showBookings() { return this.viewMode !== 'tickets'; }
    get showTickets() { return this.viewMode === 'tickets'; }
    get heading() { return this.showTickets ? 'My Digital Tickets' : 'My Bookings'; }
    get headingEyebrow() { return this.showTickets ? 'YOUR PASSES, ALWAYS CLOSE' : 'YOUR EPICEVENTZ JOURNEY'; }
    get subtitle() {
        return this.showTickets
            ? 'Every ticket, ready when you are.'
            : 'Keep track of your plans, offers, and the moments ahead.';
    }
    get hasBookings() { return this.bookings.length > 0; }
    get hasWaitlistEntries() { return this.waitlistEntries.length > 0; }
    get hasTickets() { return this.tickets.length > 0; }
    get bookingCount() { return this.bookings.length; }
    get waitlistCount() { return this.waitlistEntries.length; }
    get ticketCount() { return this.tickets.length; }
    get ratingOptions() { return RATINGS; }

    async loadData() {
        this.loading = true;
        this.errorMessage = undefined;
        try {
            let attendeeId = this._attendeeId;
            if (!attendeeId) {
                const attendee = await getCurrentAttendee();
                attendeeId = attendee?.Id;
                this._attendeeId = attendeeId;
            }
            if (!attendeeId) {
                this.errorMessage = 'Sign in with an email address to view bookings and tickets.';
                return;
            }
            const [bookings, entries, tickets] = await Promise.all([
                getMyBookings({ attendeeId }),
                getMyWaitlistEntries({ attendeeId }),
                getMyTickets({ attendeeId })
            ]);
            this.bookings = (bookings || []).map((booking) => {
                const date = booking.Event__r?.Event_Date__c
                    ? new Date(booking.Event__r.Event_Date__c)
                    : null;
                return {
                    ...booking,
                    dateLabel: date
                        ? new Intl.DateTimeFormat(undefined, {
                            weekday: 'short',
                            month: 'short',
                            day: 'numeric',
                            hour: 'numeric',
                            minute: '2-digit'
                        }).format(date)
                        : 'Date to be announced',
                    statusClass: `booking-status status-${(booking.Booking_Status__c || '').toLowerCase()}`,
                    canCancel: booking.Booking_Status__c === 'Pending' || booking.Booking_Status__c === 'Confirmed',
                    canReview: booking.Booking_Status__c === 'Confirmed'
                };
            });
            this.waitlistEntries = (entries || []).map((entry) => ({
                ...entry,
                statusClass: `waitlist-status waitlist-${(entry.Status__c || '').toLowerCase()}`,
                canClaim: entry.Status__c === 'Offered',
                canExpire: entry.Status__c === 'Offered',
                expiryLabel: entry.Status__c === 'Offered' && entry.Offer_Expiry__c
                    ? `Offer expires ${new Intl.DateTimeFormat(undefined, {
                        hour: 'numeric',
                        minute: '2-digit'
                    }).format(new Date(entry.Offer_Expiry__c))}`
                    : ''
            }));
            this.tickets = (tickets || []).map((ticket) => ({
                ...ticket,
                checkInClass: `checkin-status${ticket.Check_In_Status__c === 'Checked In' ? ' checked-in' : ''}`
            }));
        } catch (error) {
            this.errorMessage = error.body?.message || 'Your EpicEventz records could not be loaded.';
        } finally {
            this.loading = false;
        }
    }

    async cancelBooking(event) {
        this.isBusy = true;
        try {
            await cancelBooking({ bookingId: event.currentTarget.dataset.bookingId });
            this.showToast('Booking cancelled', 'Successful payments were refunded.', 'success');
            await this.loadData();
        } catch (error) {
            this.showToast('Could not cancel booking', error.body?.message || 'Please try again.', 'error');
        } finally {
            this.isBusy = false;
        }
    }

    async claimOffer(event) {
        this.isBusy = true;
        try {
            await acceptOffer({ waitlistId: event.currentTarget.dataset.entryId });
            this.showToast('Ticket claimed', 'Your booking is ready in My Bookings.', 'success');
            await this.loadData();
        } catch (error) {
            this.showToast('Offer could not be claimed', error.body?.message || 'Please try again.', 'error');
        } finally {
            this.isBusy = false;
        }
    }

    async expireOffer(event) {
        this.isBusy = true;
        try {
            await expireOffer({ waitlistId: event.currentTarget.dataset.entryId });
            this.showToast('Offer declined', 'The next person in queue can now be offered a ticket.', 'success');
            await this.loadData();
        } catch (error) {
            this.showToast('Could not update offer', error.body?.message || 'Please try again.', 'error');
        } finally {
            this.isBusy = false;
        }
    }

    openFeedback(event) {
        this.feedbackEventId = event.currentTarget.dataset.eventId;
        this.rating = '5';
        this.comments = '';
        this.showFeedbackModal = true;
    }

    closeFeedback() {
        this.showFeedbackModal = false;
    }

    handleRatingChange(event) { this.rating = event.detail.value; }
    handleCommentsChange(event) { this.comments = event.detail.value; }

    async submitFeedback() {
        this.isBusy = true;
        try {
            await submitFeedback({
                eventId: this.feedbackEventId,
                attendeeId: this._attendeeId,
                rating: Number(this.rating),
                comments: this.comments
            });
            this.showFeedbackModal = false;
            this.showToast('Thanks for sharing', 'Your feedback has been submitted.', 'success');
        } catch (error) {
            this.showToast('Feedback not submitted', error.body?.message || 'Please try again.', 'error');
        } finally {
            this.isBusy = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
