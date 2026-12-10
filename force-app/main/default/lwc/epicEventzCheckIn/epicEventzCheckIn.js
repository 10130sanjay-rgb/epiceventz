import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getOrganizerEvents from '@salesforce/apex/EpicEventzOrganizerController.getOrganizerEvents';
import getCheckInSamples from '@salesforce/apex/EpicEventzOrganizerController.getCheckInSamples';
import checkIn from '@salesforce/apex/CheckInController.checkIn';
import getCheckInStats from '@salesforce/apex/CheckInController.getCheckInStats';
import getRecentCheckIns from '@salesforce/apex/CheckInController.getRecentCheckIns';

export default class EpicEventzCheckIn extends LightningElement {
    @api mode = 'scanner';

    eventOptions = [];
    selectedEventId;
    samples = [];
    recentCheckIns = [];
    stats = { checkedIn: 0, notCheckedIn: 0, totalTickets: 0, checkInPercentage: 0 };
    qrToken = '';
    statusMessage;
    statusTitle;
    statusIcon = 'utility:success';
    statusTone = 'success';
    loading = false;
    isBusy = false;
    refreshIntervalId;
    requestSequence = 0;

    connectedCallback() {
        this.loadEvents();
        this.refreshIntervalId = window.setInterval(() => {
            if (this.selectedEventId) {
                this.loadEventData();
            }
        }, 15000);
    }

    disconnectedCallback() {
        window.clearInterval(this.refreshIntervalId);
    }

    get isScannerMode() { return this.mode !== 'stats'; }
    get isStatsMode() { return this.mode === 'stats'; }
    get hasSamples() { return this.samples.length > 0; }
    get hasRecentCheckIns() { return this.recentCheckIns.length > 0; }
    get recentCheckInCount() { return this.recentCheckIns.length; }
    get pageEyebrow() { return this.isStatsMode ? 'ORGANIZER CONTROL CENTRE' : 'WELCOME THEM IN'; }
    get pageTitle() { return this.isStatsMode ? 'Live Check-In Stats' : 'Gate Entrance Scanner'; }
    get pageSubtitle() {
        return this.isStatsMode
            ? 'Monitor attendance and the latest entries across your events.'
            : 'Verify tickets quickly and welcome attendees into your event.';
    }
    get statusCardClass() { return `status-card status-${this.statusTone}`; }
    get ringStyle() {
        const value = Number(this.stats.checkInPercentage || 0);
        return `background:conic-gradient(#31bd92 ${value}%, #e8ebf3 ${value}% 100%);`;
    }

    async loadEvents() {
        this.loading = true;
        try {
            const events = await getOrganizerEvents();
            this.eventOptions = (events || []).map((event) => ({
                label: `${event.Name} · ${event.Status__c}`,
                value: event.Id
            }));
            if (!this.selectedEventId && this.eventOptions.length) {
                this.selectedEventId = this.eventOptions[0].value;
            }
            if (this.selectedEventId) {
                await this.loadEventData();
            } else {
                this.samples = [];
                this.recentCheckIns = [];
                this.stats = { checkedIn: 0, notCheckedIn: 0, totalTickets: 0, checkInPercentage: 0 };
            }
        } catch (error) {
            this.showStatus('Unable to load events', error.body?.message || 'Please refresh and try again.', 'error');
        } finally {
            this.loading = false;
        }
    }

    async loadEventData() {
        if (!this.selectedEventId) {
            this.samples = [];
            this.recentCheckIns = [];
            this.stats = { checkedIn: 0, notCheckedIn: 0, totalTickets: 0, checkInPercentage: 0 };
            return;
        }
        const eventId = this.selectedEventId;
        const requestSequence = ++this.requestSequence;
        try {
            const requests = [
                getCheckInStats({ eventId }),
                getRecentCheckIns({ eventId })
            ];
            if (this.isScannerMode) {
                requests.push(getCheckInSamples({ eventId }));
            }
            const results = await Promise.all(requests);
            if (requestSequence !== this.requestSequence || eventId !== this.selectedEventId) {
                return;
            }
            this.stats = results[0];
            this.recentCheckIns = results[1] || [];
            this.samples = this.isScannerMode ? results[2] || [] : [];
        } catch (error) {
            if (requestSequence === this.requestSequence) {
                this.showStatus('Unable to load event stats', error.body?.message || 'Please refresh and try again.', 'error');
            }
        }
    }

    handleEventChange(event) {
        this.selectedEventId = event.detail.value;
        this.statusMessage = undefined;
        this.loadEventData();
    }

    handleTokenChange(event) {
        this.qrToken = event.detail.value;
    }

    handleTokenKeyup(event) {
        if (event.key === 'Enter') {
            this.verifyToken();
        }
    }

    async quickScan(event) {
        this.qrToken = event.currentTarget.dataset.token;
        await this.verifyToken();
    }

    async verifyToken() {
        const token = (this.qrToken || '').trim();
        if (!token) {
            this.showStatus('Token required', 'Enter a ticket QR token to verify entry.', 'error');
            return;
        }
        this.isBusy = true;
        try {
            const ticket = await checkIn({ qrToken: token });
            this.showStatus(
                'Entry approved',
                `${ticket.QR_Token__c} checked in successfully.`,
                'success'
            );
            this.dispatchEvent(new ShowToastEvent({
                title: 'Check-in successful',
                message: 'Ticket verified and marked Checked In.',
                variant: 'success'
            }));
            await this.loadEventData();
        } catch (error) {
            this.showStatus(
                'Entry not approved',
                error.body?.message || 'The ticket could not be verified.',
                'error'
            );
        } finally {
            this.isBusy = false;
        }
    }

    async refreshCurrentEvent() {
        if (!this.eventOptions.length) {
            await this.loadEvents();
        } else {
            await this.loadEventData();
        }
    }

    showStatus(title, message, tone) {
        this.statusTitle = title;
        this.statusMessage = message;
        this.statusTone = tone;
        this.statusIcon = tone === 'success' ? 'utility:success' : 'utility:error';
    }
}
