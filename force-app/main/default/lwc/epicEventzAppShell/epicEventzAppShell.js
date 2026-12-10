import { LightningElement } from 'lwc';
import getCurrentAttendee from '@salesforce/apex/EpicEventzPortalController.getCurrentAttendee';
import getOrCreateAttendeeByEmail from '@salesforce/apex/EpicEventzPortalController.getOrCreateAttendeeByEmail';

const ATTENDEE_SESSION_KEY = 'epicEventz.activeAttendee';
const ATTENDEE_NAV = [
    { label: 'Home', view: 'home', icon: 'utility:home' },
    { label: 'Explore Events', view: 'discovery', icon: 'utility:search' },
    { label: 'My Bookings', view: 'myBookings', icon: 'utility:ticket' },
    { label: 'My Tickets', view: 'myTickets', icon: 'utility:scan' },
    { label: 'Support', view: 'support', icon: 'utility:help' }
];

const ORGANIZER_NAV = [
    { label: 'Dashboard', view: 'dashboard', icon: 'utility:dashboard' },
    { label: 'Event Management', view: 'eventManagement', icon: 'utility:event' },
    { label: 'Ticket Management', view: 'ticketManagement', icon: 'utility:ticket' },
    { label: 'Booking Management', view: 'bookingManagement', icon: 'utility:ticket' },
    { label: 'Inventory & Waitlist', view: 'waitlist', icon: 'utility:queue' },
    { label: 'Check-In Stats', view: 'checkin', icon: 'utility:chart' },
    { label: 'Revenue & Expenses', view: 'revenue', icon: 'utility:currency' }
];

export default class EpicEventzAppShell extends LightningElement {
    experience = 'attendee';
    activeView = 'home';
    attendeeId;
    profileName = 'Guest';
    selectedEventId;
    selectedCategory;
    loadError;
    openCreateEventOnLoad = false;
    isProfileMenuOpen = false;
    isAttendeeSignInOpen = false;
    signInName = '';
    signInEmail = '';
    signInError;
    isSigningIn = false;
    organizerSearchTerm = '';

    connectedCallback() {
        if (this.restoreAttendeeSession()) {
            return;
        }
        this.loadCurrentAttendee();
    }

    restoreAttendeeSession() {
        try {
            const storedProfile = window.sessionStorage.getItem(ATTENDEE_SESSION_KEY);
            if (!storedProfile) {
                return false;
            }
            const attendee = JSON.parse(storedProfile);
            if (!attendee?.attendeeId || !attendee?.name) {
                window.sessionStorage.removeItem(ATTENDEE_SESSION_KEY);
                return false;
            }
            this.attendeeId = attendee.attendeeId;
            this.profileName = attendee.name;
            return true;
        } catch {
            this.loadError = 'The saved attendee profile could not be restored.';
            return false;
        }
    }

    async loadCurrentAttendee() {
        try {
            const attendee = await getCurrentAttendee();
            if (attendee) {
                this.attendeeId = attendee.Id;
                this.profileName = attendee.Name;
            } else {
                this.attendeeId = undefined;
                this.profileName = 'Guest';
            }
        } catch (error) {
            this.attendeeId = undefined;
            this.profileName = 'Guest';
            this.loadError = error.body?.message || 'Unable to load the attendee profile.';
        }
    }

    get navigationItems() {
        const items = this.experience === 'attendee' ? ATTENDEE_NAV : ORGANIZER_NAV;
        return items.map((item) => ({
            ...item,
            isDashboardIcon: this.experience === 'organizer' && item.view === 'dashboard',
            isTicketManagementIcon: this.experience === 'organizer' && item.view === 'ticketManagement',
            isBookingManagementIcon: this.experience === 'organizer' && item.view === 'bookingManagement',
            isStandardIcon: !(this.experience === 'organizer' &&
                ['dashboard', 'ticketManagement', 'bookingManagement'].includes(item.view)),
            cssClass: `${this.experience === 'organizer' ? 'sidebar-nav-item' : 'nav-item'}${this.activeView === item.view ||
                (this.activeView === 'eventDetails' && item.view === 'discovery') ? ' nav-item-active' : ''}`
        }));
    }

    get topbarClass() {
        return `topbar${this.isOrganizerExperience ? ' topbar-organizer' : ''}`;
    }

    get attendeeModeClass() {
        return `experience-button${this.experience === 'attendee' ? ' experience-active' : ''}`;
    }

    get isAttendeeExperience() { return this.experience === 'attendee'; }

    get organizerModeClass() {
        return `experience-button${this.experience === 'organizer' ? ' experience-active' : ''}`;
    }

    get isOrganizerExperience() { return this.experience === 'organizer'; }

    get avatarInitial() {
        return this.profileName ? this.profileName.substring(0, 1).toUpperCase() : 'G';
    }

    toggleProfileMenu() {
        this.isProfileMenuOpen = !this.isProfileMenuOpen;
    }

    openAttendeeSignIn() {
        this.isProfileMenuOpen = false;
        this.signInName = this.profileName === 'Guest' ? '' : this.profileName;
        this.signInEmail = '';
        this.signInError = undefined;
        this.isAttendeeSignInOpen = true;
    }

    closeAttendeeSignIn() {
        if (this.isSigningIn) {
            return;
        }
        this.isAttendeeSignInOpen = false;
        this.signInError = undefined;
    }

    handleModalBackdropClick(event) {
        if (event.target === event.currentTarget) {
            this.closeAttendeeSignIn();
        }
    }

    stopModalClick(event) {
        event.stopPropagation();
    }

    handleSignInNameChange(event) {
        this.signInName = event.detail.value;
    }

    handleSignInEmailChange(event) {
        this.signInEmail = event.detail.value;
    }

    async submitAttendeeSignIn(event) {
        event.preventDefault();
        this.signInError = undefined;
        const inputs = [...this.template.querySelectorAll('lightning-input')];
        if (!inputs.every((input) => input.reportValidity())) {
            return;
        }

        this.isSigningIn = true;
        try {
            const attendee = await getOrCreateAttendeeByEmail({
                name: this.signInName,
                email: this.signInEmail
            });
            this.attendeeId = attendee.Id;
            this.profileName = attendee.Name;
            this.loadError = undefined;
            try {
                window.sessionStorage.setItem(ATTENDEE_SESSION_KEY, JSON.stringify({
                    attendeeId: attendee.Id,
                    name: attendee.Name
                }));
            } catch {
                this.loadError = 'The attendee was selected, but could not be saved for this browser tab.';
            }
            this.isAttendeeSignInOpen = false;
        } catch (error) {
            this.signInError = error.body?.message || 'The attendee profile could not be loaded.';
        } finally {
            this.isSigningIn = false;
        }
    }

    logoutFromSalesforce() {
        this.isProfileMenuOpen = false;
        try {
            window.sessionStorage.removeItem(ATTENDEE_SESSION_KEY);
        } catch {
            this.loadError = 'The saved attendee profile could not be cleared.';
        }
        window.location.assign('/secur/logout.jsp');
    }

    get showNoAttendeeNotice() {
        return this.experience === 'attendee' && !this.attendeeId && !this.loadError;
    }

    get isHome() { return this.activeView === 'home'; }
    get isDiscovery() { return this.activeView === 'discovery'; }
    get isEventDetails() { return this.activeView === 'eventDetails'; }
    get isMyBookings() { return this.activeView === 'myBookings'; }
    get isMyTickets() { return this.activeView === 'myTickets'; }
    get isSupport() { return this.activeView === 'support'; }
    get isDashboard() {
        return this.activeView === 'dashboard' ||
            this.activeView === 'createEvent';
    }
    get isEventManagement() {
        return this.experience === 'organizer' && this.activeView === 'eventManagement';
    }
    get isBookingManagement() {
        return this.experience === 'organizer' && this.activeView === 'bookingManagement';
    }
    get isTicketManagement() {
        return this.experience === 'organizer' && this.activeView === 'ticketManagement';
    }
    get isRevenue() { return this.activeView === 'revenue'; }
    get isWaitlist() { return this.activeView === 'waitlist'; }
    get isOrganizerCheckIn() {
        return this.experience === 'organizer' && this.activeView === 'checkin';
    }
    handleExperienceChange(event) {
        this.experience = event.currentTarget.dataset.mode === 'organizer'
            ? 'organizer'
            : 'attendee';
        this.activeView = this.experience === 'organizer' ? 'dashboard' : 'home';
        this.openCreateEventOnLoad = false;
        this.selectedEventId = undefined;
    }

    handleOrganizerSearch(event) {
        this.organizerSearchTerm = event.detail.value;
    }

    handleNavigation(event) {
        const requestedView = event.currentTarget.dataset.view;
        this.openCreateEventOnLoad = requestedView === 'createEvent';
        this.activeView = requestedView;
        if (requestedView !== 'discovery' && requestedView !== 'createEvent') {
            this.selectedCategory = undefined;
        }
    }

    handleCreateEventClose() {
        this.openCreateEventOnLoad = false;
        if (this.activeView === 'createEvent') {
            this.activeView = 'dashboard';
        }
    }

    showHome() {
        this.experience = 'attendee';
        this.activeView = 'home';
    }

    handleViewEvents(event) {
        this.selectedCategory = event.detail?.category;
        this.experience = 'attendee';
        this.activeView = 'discovery';
    }

    handleEventSelect(event) {
        this.selectedEventId = event.detail.eventId;
        this.activeView = 'eventDetails';
    }

    handleBackToDiscovery() {
        this.activeView = 'discovery';
    }

    handleBookingComplete() {
        this.activeView = 'myBookings';
    }
}
