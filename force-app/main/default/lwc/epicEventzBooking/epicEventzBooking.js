import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import createBooking from '@salesforce/apex/BookingController.createBooking';
import getCurrentAttendee from '@salesforce/apex/EpicEventzPortalController.getCurrentAttendee';
import processPayment from '@salesforce/apex/PaymentController.processPayment';
import addToWaitlist from '@salesforce/apex/WaitlistController.addToWaitlist';

const PAYMENT_OPTIONS = [
    { label: 'UPI', value: 'UPI' },
    { label: 'Card', value: 'Card' }
];

export default class EpicEventzBooking extends LightningElement {
    _ticketTypes = [];
    _eventId;
    _attendeeId;
    selectedTierId;
    promoCode = '';
    paymentMethod = 'UPI';
    bookingId;
    bookingTotal = 0;
    isBusy = false;
    showCheckout = false;
    errorMessage;
    checkoutError;
    successMessage;

    @api
    get ticketTypes() {
        return this._ticketTypes;
    }

    set ticketTypes(value) {
        this._ticketTypes = value || [];
        if (!this.selectedTierId && this._ticketTypes.length) {
            this.selectedTierId = this._ticketTypes[0].Id;
        }
    }

    @api
    get eventId() { return this._eventId; }
    set eventId(value) { this._eventId = value; }

    @api
    get attendeeId() { return this._attendeeId; }
    set attendeeId(value) { this._attendeeId = value; }

    get hasTicketTypes() {
        return this._ticketTypes.length > 0;
    }

    get selectedTier() {
        return this._ticketTypes.find((tier) => tier.Id === this.selectedTierId);
    }

    get tiers() {
        return this._ticketTypes.map((tier) => {
            const available = Number(tier.Available_Quantity__c || 0);
            return {
                ...tier,
                isSelected: tier.Id === this.selectedTierId,
                isSoldOut: available <= 0,
                inventoryLabel: available > 0 ? `${available} available` : 'Currently unavailable',
                cssClass: `tier-option${tier.Id === this.selectedTierId ? ' tier-selected' : ''}${available <= 0 ? ' tier-soldout' : ''}`
            };
        });
    }

    get isSoldOut() {
        return !this.selectedTier || Number(this.selectedTier.Available_Quantity__c || 0) <= 0;
    }

    get paymentMethodOptions() {
        return PAYMENT_OPTIONS;
    }

    selectTier(event) {
        this.selectedTierId = event.currentTarget.dataset.tierId;
        this.errorMessage = undefined;
        this.successMessage = undefined;
    }

    handlePromoChange(event) {
        this.promoCode = event.detail.value;
    }

    handlePaymentMethod(event) {
        this.paymentMethod = event.detail.value;
    }

    async reserveAndCheckout() {
        this.errorMessage = undefined;
        this.successMessage = undefined;
        if (!this.selectedTier || this.isSoldOut) {
            this.errorMessage = 'Choose a ticket tier with available inventory.';
            return;
        }
        this.isBusy = true;
        try {
            if (!this._attendeeId) {
                const attendee = await getCurrentAttendee();
                this._attendeeId = attendee?.Id;
            }
            if (!this._attendeeId) {
                this.errorMessage = 'Sign in with an email address to book tickets.';
                return;
            }
            const booking = await createBooking({
                eventId: this._eventId,
                attendeeId: this._attendeeId,
                ticketTypeId: this.selectedTierId,
                quantity: 1,
                promoCode: this.promoCode,
                reminderConfirmed: false
            });
            this.bookingId = booking.Id;
            this.bookingTotal = booking.Total_Amount__c;
            this.showCheckout = true;
        } catch (error) {
            this.errorMessage = error.body?.message || 'The booking could not be created.';
        } finally {
            this.isBusy = false;
        }
    }

    async completePayment() {
        await this.processPaymentResult(true);
    }

    async simulateFailure() {
        await this.processPaymentResult(false);
    }

    async processPaymentResult(simulateSuccess) {
        this.isBusy = true;
        this.checkoutError = undefined;
        try {
            const payment = await processPayment({
                bookingId: this.bookingId,
                paymentMethod: this.paymentMethod,
                simulateSuccess
            });
            if (simulateSuccess && payment.Payment_Status__c === 'Success') {
                this.showCheckout = false;
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Booking confirmed',
                    message: 'Your digital ticket is ready in My Tickets.',
                    variant: 'success'
                }));
                this.dispatchEvent(new CustomEvent('bookingcomplete'));
            } else {
                this.checkoutError = 'Payment failed in this simulation. You can try again with another method.';
            }
        } catch (error) {
            this.checkoutError = error.body?.message || 'Payment could not be processed.';
        } finally {
            this.isBusy = false;
        }
    }

    async joinWaitlist() {
        if (!this._attendeeId) {
            this.isBusy = true;
            this.errorMessage = undefined;
            try {
                const attendee = await getCurrentAttendee();
                this._attendeeId = attendee?.Id;
            } catch (error) {
                this.errorMessage = error.body?.message || 'Your attendee profile could not be loaded.';
                this.isBusy = false;
                return;
            }
            if (!this._attendeeId) {
                this.errorMessage = 'Sign in with an email address to join the waitlist.';
                this.isBusy = false;
                return;
            }
        }
        this.isBusy = true;
        this.errorMessage = undefined;
        try {
            await addToWaitlist({
                eventId: this._eventId,
                attendeeId: this._attendeeId,
                ticketTypeId: this.selectedTierId
            });
            this.successMessage = 'You’re on the waitlist. We’ll show your offer in My Bookings.';
        } catch (error) {
            this.errorMessage = error.body?.message || 'You could not be added to the waitlist.';
        } finally {
            this.isBusy = false;
        }
    }

    closeCheckout() {
        this.showCheckout = false;
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
