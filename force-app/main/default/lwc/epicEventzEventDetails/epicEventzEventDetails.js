import { LightningElement, api } from 'lwc';
import getEventDetails from '@salesforce/apex/EpicEventzCatalogController.getEventDetails';

const CATEGORY_ART = {
    Technology: 'detail-tech',
    Music: 'detail-music',
    Business: 'detail-business',
    Sports: 'detail-sports',
    Workshop: 'detail-workshop'
};

export default class EpicEventzEventDetails extends LightningElement {
    eventRecord;
    ticketTypes = [];
    loading = false;
    errorMessage;
    _eventId;
    _attendeeId;

    @api
    get eventId() {
        return this._eventId;
    }

    set eventId(value) {
        this._eventId = value;
        if (value) {
            this.loadDetails();
        }
    }

    @api
    get attendeeId() {
        return this._attendeeId;
    }

    set attendeeId(value) {
        this._attendeeId = value;
    }

    get heroClass() {
        const categoryClass = this.eventRecord
            ? CATEGORY_ART[this.eventRecord.Event_Category__c] || 'detail-default'
            : 'detail-default';
        return `detail-hero ${categoryClass}`;
    }

    get cityLabel() {
        return this.eventRecord?.Venue__r?.City__c || 'Location to be announced';
    }

    get venueName() {
        return this.eventRecord?.Venue__r?.Name || 'Venue to be announced';
    }

    get description() {
        return this.eventRecord?.Description__c || 'Join us for a thoughtfully curated experience. More details will be shared soon.';
    }

    get availableLabel() {
        const available = this.eventRecord?.Available_Tickets__c || 0;
        return `${available} ${available === 1 ? 'ticket' : 'tickets'} left`;
    }

    get dateParts() {
        if (!this.eventRecord?.Event_Date__c) {
            return {};
        }
        const date = new Date(this.eventRecord.Event_Date__c);
        return {
            month: new Intl.DateTimeFormat(undefined, { month: 'short' }).format(date).toUpperCase(),
            day: new Intl.DateTimeFormat(undefined, { day: '2-digit' }).format(date),
            weekday: new Intl.DateTimeFormat(undefined, { weekday: 'long' }).format(date),
            dateTime: new Intl.DateTimeFormat(undefined, {
                weekday: 'long',
                month: 'long',
                day: 'numeric',
                hour: 'numeric',
                minute: '2-digit'
            }).format(date)
        };
    }

    get dateMonth() { return this.dateParts.month || 'TBA'; }
    get dateDay() { return this.dateParts.day || '--'; }
    get dateWeekday() { return this.dateParts.weekday || 'Date to be announced'; }
    get dateTimeLabel() { return this.dateParts.dateTime || 'Date to be announced'; }

    async loadDetails() {
        this.loading = true;
        this.errorMessage = undefined;
        this.eventRecord = undefined;
        try {
            const details = await getEventDetails({ eventId: this._eventId });
            this.eventRecord = details.eventRecord;
            this.ticketTypes = details.ticketTypes || [];
        } catch (error) {
            this.errorMessage = error.body?.message || 'Event details could not be loaded.';
        } finally {
            this.loading = false;
        }
    }

    goBack() {
        this.dispatchEvent(new CustomEvent('back'));
    }

    handleBookingComplete() {
        this.dispatchEvent(new CustomEvent('bookingcomplete'));
    }
}
