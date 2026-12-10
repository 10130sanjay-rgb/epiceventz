import { LightningElement, api } from 'lwc';
import getRecommendations from '@salesforce/apex/EpicEventzCatalogController.getRecommendations';

const CATEGORY_DATA = [
    { name: 'Technology', icon: 'utility:connected_apps', symbol: '✦', artClass: 'event-art art-tech' },
    { name: 'Music', icon: 'utility:volume_high', symbol: '♫', artClass: 'event-art art-music' },
    { name: 'Business', icon: 'utility:groups', symbol: '↗', artClass: 'event-art art-business' },
    { name: 'Sports', icon: 'utility:athlete', symbol: '◎', artClass: 'event-art art-sports' },
    { name: 'Workshop', icon: 'utility:edit', symbol: '✳', artClass: 'event-art art-workshop' }
];

export default class EpicEventzHome extends LightningElement {
    recommendations = [];
    loading = false;
    errorMessage;
    _attendeeId;

    @api
    get attendeeId() {
        return this._attendeeId;
    }

    set attendeeId(value) {
        this._attendeeId = value;
        if (value) {
            this.loadRecommendations();
        } else {
            this.recommendations = [];
        }
    }

    get categories() {
        return CATEGORY_DATA.map((category) => ({
            ...category,
            cssClass: `category-button category-${category.name.toLowerCase()}`
        }));
    }

    get hasRecommendations() {
        return this.recommendations.length > 0;
    }

    async loadRecommendations() {
        this.loading = true;
        this.errorMessage = undefined;
        try {
            const results = await getRecommendations({ attendeeId: this._attendeeId });
            this.recommendations = (results || []).map((item) => {
                const category = CATEGORY_DATA.find((entry) => entry.name === item.eventRecord.Event_Category__c);
                const eventDate = item.eventRecord.Event_Date__c
                    ? new Date(item.eventRecord.Event_Date__c)
                    : null;
                return {
                    ...item,
                    artClass: category ? category.artClass : 'event-art art-default',
                    symbol: category ? category.symbol : '✦',
                    dateLabel: eventDate
                        ? new Intl.DateTimeFormat(undefined, { month: 'short', day: 'numeric' }).format(eventDate)
                        : 'Date to be announced',
                    cityLabel: item.eventRecord.Venue__r?.City__c || 'Location to be announced'
                };
            });
        } catch (error) {
            this.errorMessage = error.body?.message || 'Recommendations could not be loaded.';
        } finally {
            this.loading = false;
        }
    }

    openExplore() {
        this.dispatchEvent(new CustomEvent('viewevents', { detail: { category: undefined } }));
    }

    handleCategory(event) {
        this.dispatchEvent(new CustomEvent('viewevents', {
            detail: { category: event.currentTarget.dataset.category }
        }));
    }

    selectEvent(event) {
        this.dispatchEvent(new CustomEvent('selectevent', {
            detail: { eventId: event.currentTarget.dataset.eventId }
        }));
    }
}
