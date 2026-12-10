import { LightningElement, api } from 'lwc';
import getPublishedEvents from '@salesforce/apex/EpicEventzCatalogController.getPublishedEvents';

const CATEGORIES = ['Technology', 'Music', 'Business', 'Sports', 'Workshop'];
const CATEGORY_ART = {
    Technology: ['art-tech', '✦'],
    Music: ['art-music', '♫'],
    Business: ['art-business', '↗'],
    Sports: ['art-sports', '◎'],
    Workshop: ['art-workshop', '✳']
};

export default class EpicEventzDiscovery extends LightningElement {
    @api attendeeId;
    events = [];
    selectedCategory;
    city = '';
    maxPrice = '';
    loading = false;
    errorMessage;
    _categoryFilter;

    @api
    get categoryFilter() {
        return this._categoryFilter;
    }

    set categoryFilter(value) {
        this._categoryFilter = value || undefined;
        this.selectedCategory = this._categoryFilter;
        this.loadEvents();
    }

    connectedCallback() {
        this.loadEvents();
    }

    get categories() {
        return CATEGORIES.map((name) => ({
            name,
            cssClass: `category-pill-button${name === this.selectedCategory ? ' category-pill-selected' : ''}`
        }));
    }

    get allCategoryClass() {
        return `category-pill-button${!this.selectedCategory ? ' category-pill-selected' : ''}`;
    }

    get hasEvents() {
        return this.events.length > 0;
    }

    get resultsLabel() {
        return `${this.events.length} ${this.events.length === 1 ? 'experience' : 'experiences'} to explore`;
    }

    async loadEvents() {
        this.loading = true;
        this.errorMessage = undefined;
        try {
            const result = await getPublishedEvents({
                category: this.selectedCategory || null,
                city: this.city.trim() || null,
                maxPrice: this.maxPrice === '' ? null : Number(this.maxPrice)
            });
            this.events = (result || []).map((event) => {
                const [artClass, symbol] = CATEGORY_ART[event.Event_Category__c] || ['art-default', '✦'];
                const date = event.Event_Date__c ? new Date(event.Event_Date__c) : null;
                return {
                    ...event,
                    artClass: `event-art ${artClass}`,
                    symbol,
                    dateLabel: date
                        ? new Intl.DateTimeFormat(undefined, { weekday: 'short', month: 'short', day: 'numeric' }).format(date)
                        : 'Date to be announced',
                    cityLabel: event.Venue__r?.City__c || 'Location to be announced'
                };
            });
        } catch (error) {
            this.errorMessage = error.body?.message || 'Events could not be loaded. Please try again.';
            this.events = [];
        } finally {
            this.loading = false;
        }
    }

    handleCategory(event) {
        this.selectedCategory = event.currentTarget.dataset.category || undefined;
        this.loadEvents();
    }

    handleCityChange(event) {
        this.city = event.detail.value;
        this.loadEvents();
    }

    handlePriceChange(event) {
        this.maxPrice = event.detail.value;
        this.loadEvents();
    }

    clearFilters() {
        this.selectedCategory = undefined;
        this.city = '';
        this.maxPrice = '';
        this.loadEvents();
    }

    selectEvent(event) {
        this.dispatchEvent(new CustomEvent('selectevent', {
            detail: { eventId: event.currentTarget.dataset.eventId }
        }));
    }
}
