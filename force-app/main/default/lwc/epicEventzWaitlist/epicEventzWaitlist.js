import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getEvents from '@salesforce/apex/WaitlistController.getEvents';
import getTicketTiers from '@salesforce/apex/WaitlistController.getTicketTiers';
import getQueue from '@salesforce/apex/WaitlistController.getQueue';
import expireOffer from '@salesforce/apex/WaitlistController.expireOffer';

export default class EpicEventzWaitlist extends LightningElement {
    tiers = [];
    queue = [];
    events = [];
    selectedEventId = 'all';
    loading = false;
    isBusy = false;
    errorMessage;
    requestId = 0;

    connectedCallback() {
        this.loadQueue();
    }

    get eventOptions() {
        return [
            { label: 'All Events', value: 'all' },
            ...this.events.map((eventRecord) => ({
                label: eventRecord.Name,
                value: eventRecord.Id
            }))
        ];
    }
    get activeEventSubtitle() {
        const selectedEvent = this.events.find((eventRecord) => eventRecord.Id === this.selectedEventId);
        const eventName = selectedEvent ? selectedEvent.Name : 'All Events';
        return `Showing inventory & waitlist for: ${eventName}`;
    }
    get hasTiers() { return this.tiers.length > 0; }
    get hasQueue() { return this.queue.length > 0; }
    get tierCount() { return this.tiers.length; }
    get waitingCount() { return this.queue.filter((entry) => entry.Status__c === 'Waiting').length; }
    get offeredCount() { return this.queue.filter((entry) => entry.Status__c === 'Offered').length; }

    handleEventChange(event) {
        this.selectedEventId = event.detail.value;
        this.loadQueue();
    }

    async loadQueue() {
        const currentRequestId = ++this.requestId;
        this.loading = true;
        this.errorMessage = undefined;
        try {
            const eventId = this.selectedEventId === 'all' ? null : this.selectedEventId;
            const requests = [
                getTicketTiers({ eventId }),
                getQueue({ eventId })
            ];
            if (this.events.length === 0) {
                requests.push(getEvents());
            }
            const results = await Promise.all(requests);
            if (currentRequestId !== this.requestId) {
                return;
            }
            const [tiers, queue] = results;
            if (results.length === 3) {
                this.events = results[2] || [];
            }
            this.tiers = (tiers || []).map((tier) => {
                const total = Number(tier.Total_Quantity__c || 0);
                const available = Number(tier.Available_Quantity__c || 0);
                const percent = total > 0 ? Math.max(0, Math.min(100, available / total * 100)) : 0;
                return {
                    ...tier,
                    barStyle: `width:${percent}%;`,
                    stockLabel: available === 0 ? 'Sold out' : available <= 2 ? 'Selling fast' : 'Available',
                    stockClass: `stock-label${available === 0 ? ' stock-soldout' : available <= 2 ? ' stock-selling-fast' : ' stock-available'}`,
                    iconClass: `tier-icon${available === 0 ? ' tier-icon-alert' : ''}`
                };
            });
            this.queue = (queue || []).map((entry) => ({
                ...entry,
                statusClass: `status-pill status-${(entry.Status__c || '').toLowerCase()}`,
                canExpire: entry.Status__c === 'Offered'
            }));
        } catch (error) {
            if (currentRequestId === this.requestId) {
                this.errorMessage = error.body?.message || 'Inventory and waitlist data could not be loaded.';
            }
        } finally {
            if (currentRequestId === this.requestId) {
                this.loading = false;
            }
        }
    }

    async handleExpire(event) {
        this.isBusy = true;
        try {
            await expireOffer({ waitlistId: event.currentTarget.dataset.entryId });
            this.dispatchEvent(new ShowToastEvent({
                title: 'Offer expired',
                message: 'The next eligible attendee can now be offered a ticket.',
                variant: 'success'
            }));
            await this.loadQueue();
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Offer not updated',
                message: error.body?.message || 'Please try again.',
                variant: 'error'
            }));
        } finally {
            this.isBusy = false;
        }
    }
}
