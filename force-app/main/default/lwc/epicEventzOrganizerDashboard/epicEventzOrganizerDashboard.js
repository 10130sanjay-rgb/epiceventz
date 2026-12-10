import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LightningConfirm from 'lightning/confirm';
import getAllBookings from '@salesforce/apex/EpicEventzOrganizerController.getAllBookings';
import getAllTicketTypes from '@salesforce/apex/EpicEventzOrganizerController.getAllTicketTypes';
import saveTicketType from '@salesforce/apex/EpicEventzOrganizerController.saveTicketType';
import getDashboardData from '@salesforce/apex/EpicEventzOrganizerController.getDashboardData';
import getFinancialDashboardData from '@salesforce/apex/EpicEventzOrganizerController.getFinancialDashboardData';
import getOrganizerEvents from '@salesforce/apex/EpicEventzOrganizerController.getOrganizerEvents';
import getEventTicketTiers from '@salesforce/apex/EpicEventzOrganizerController.getEventTicketTiers';
import saveEventWithTiers from '@salesforce/apex/EpicEventzOrganizerController.saveEventWithTiers';
import publishEvent from '@salesforce/apex/EpicEventzOrganizerController.publishEvent';
import deleteEventRecord from '@salesforce/apex/EpicEventzOrganizerController.deleteEvent';
import createExpense from '@salesforce/apex/EpicEventzOrganizerController.createExpense';
import cancelBooking from '@salesforce/apex/BookingController.cancelBooking';

const CATEGORIES = ['Technology', 'Music', 'Business', 'Sports', 'Workshop'];
const EVENT_STATUSES = ['Published', 'Draft', 'Sold Out', 'Completed', 'Cancelled'];
const BOOKING_STATUSES = ['Confirmed', 'Pending', 'Cancelled', 'Waitlisted'];
const TICKET_FILTER_STATUSES = ['Active', 'Sold Out', 'Inactive'];
const EXPENSE_CATEGORIES = ['Venue', 'Marketing', 'Catering', 'Tech/AV', 'Staff'];
const EVENT_PAGE_SIZE = 10;

const EMPTY_EVENT_FORM = {
    eventName: '',
    venueId: undefined,
    category: 'Technology',
    eventDate: '',
    totalCapacity: '',
    basePrice: '',
    salesTarget: ''
};
const DEFAULT_TICKET_TIERS = [
    { Name: 'Early Bird', Price__c: '', Total_Quantity__c: '' },
    { Name: 'General', Price__c: '', Total_Quantity__c: '' },
    { Name: 'VIP', Price__c: '', Total_Quantity__c: '' }
];

const EMPTY_EXPENSE_FORM = {
    eventId: undefined,
    expenseName: '',
    category: 'Venue',
    amount: ''
};
const EMPTY_TICKET_FORM = {
    Id: undefined,
    Event__c: '',
    Name: '',
    Price__c: '',
    Total_Quantity__c: '',
    Is_Active__c: true
};

export default class EpicEventzOrganizerDashboard extends LightningElement {
    @api searchTerm = '';
    _activeTab = 'dashboard';

    dashboard;
    financialDashboard;
    financialEventId;
    events = [];
    bookings = [];
    ticketTypes = [];
    selectedEventId;
    loading = false;
    isBusy = false;
    errorMessage;
    formError;
    showEventModal = false;
    showExpenseModal = false;
    showBookingDetailsModal = false;
    showAllRecent = false;
    dashboardRequestId = 0;
    bookingRequestId = 0;
    bookingLoading = false;
    bookingError;
    selectedBooking;
    bookingSearchTerm = '';
    bookingEventFilter = 'ALL';
    bookingStatusFilter = 'ALL';
    bookingCurrentPage = 1;
    ticketTypesLoading = false;
    ticketTypesError;
    ticketTypeSearchTerm = '';
    ticketEventFilter = 'ALL';
    ticketStatusFilter = 'ALL';
    ticketCurrentPage = 1;
    showTicketTypeModal = false;
    ticketTypeForm = { ...EMPTY_TICKET_FORM };
    ticketTypeFormError;
    ticketTypeSaving = false;
    editingEventId;
    ticketTiers = [];
    deletedTierIds = [];
    capacityManuallyOverridden = false;
    basePriceManuallyOverridden = false;
    nextTierKey = 0;
    manageSearchTerm = '';
    manageCategoryFilter = 'ALL';
    manageStatusFilter = 'ALL';
    manageCurrentPage = 1;
    form = { ...EMPTY_EVENT_FORM };
    expenseForm = { ...EMPTY_EXPENSE_FORM };
    _openCreateEvent = false;

    @api
    get activeTab() {
        return this._activeTab;
    }

    set activeTab(value) {
        const nextTab = ['revenue', 'eventManagement', 'bookingManagement', 'ticketManagement'].includes(value)
            ? value
            : 'dashboard';
        const changed = nextTab !== this._activeTab;
        this._activeTab = nextTab;
        if (changed && this.isConnected) {
            this.loadActiveTab();
        }
    }

    @api
    get openCreateEvent() {
        return this._openCreateEvent;
    }

    set openCreateEvent(value) {
        this._openCreateEvent = value;
        if (value) {
            this.openEventModal();
        }
    }

    connectedCallback() {
        this.loadActiveTab();
        if (this._openCreateEvent) {
            this.showEventModal = true;
        }
    }

    loadActiveTab() {
        if (this._activeTab === 'revenue') {
            this.selectedEventId = undefined;
            this.dashboard = undefined;
            this.loadFinancialDashboard();
            return;
        }
        this.selectedEventId = undefined;
        this.dashboard = undefined;
        this.events = [];
        this.loadOrganizerEvents();
        if (this._activeTab === 'bookingManagement') {
            this.loadAllBookings();
        }
        if (this._activeTab === 'ticketManagement') {
            this.loadAllTicketTypes();
        }
    }

    get categoryOptions() {
        return CATEGORIES.map((value) => ({ label: value, value }));
    }

    get expenseCategoryOptions() {
        return EXPENSE_CATEGORIES.map((value) => ({ label: value, value }));
    }

    get searchValue() { return (this.searchTerm || '').trim().toLowerCase(); }
    get isFinancialView() { return this._activeTab === 'revenue'; }
    get isEventManagementView() { return this._activeTab === 'eventManagement'; }
    get isBookingManagementView() { return this._activeTab === 'bookingManagement'; }
    get isTicketManagementView() { return this._activeTab === 'ticketManagement'; }
    get isEditingEvent() { return Boolean(this.editingEventId); }
    get eventModalTitle() { return this.isEditingEvent ? 'Edit event' : 'Create event & ticket tier'; }
    get eventSaveLabel() { return this.isEditingEvent ? 'Save changes' : 'Save as draft'; }
    get showFinancialView() { return this.isFinancialView; }
    get showEventManagement() { return this.isEventManagementView; }
    get showBookingManagement() { return this.isBookingManagementView; }
    get showTicketManagement() { return this.isTicketManagementView; }
    get showEventSelection() {
        return !this.isFinancialView && !this.isEventManagementView &&
            !this.isBookingManagementView && !this.isTicketManagementView && !this.selectedEventId;
    }
    get showEventDashboard() {
        return !this.isFinancialView && !this.isEventManagementView &&
            !this.isBookingManagementView && !this.isTicketManagementView &&
            Boolean(this.selectedEventId);
    }
    get bookingStatusOptions() {
        return [
            { label: 'All Status', value: 'ALL' },
            ...BOOKING_STATUSES.map((value) => ({ label: value, value }))
        ];
    }
    get bookingEventOptions() {
        return [
            { label: 'All Events', value: 'ALL' },
            ...this.events.map((event) => ({ label: event.Name, value: event.Id }))
        ];
    }
    get filteredBookings() {
        const search = this.bookingSearchTerm.trim().toLowerCase();
        return this.bookings
            .filter((booking) =>
                (!search ||
                    String(booking.Booking_Reference__c || '').toLowerCase().includes(search) ||
                    String(booking.Attendee__r?.Name || '').toLowerCase().includes(search)) &&
                (this.bookingEventFilter === 'ALL' || booking.Event__c === this.bookingEventFilter) &&
                (this.bookingStatusFilter === 'ALL' ||
                    booking.Booking_Status__c === this.bookingStatusFilter)
            )
            .map((booking) => this.prepareBooking(booking));
    }
    get bookingCount() { return this.filteredBookings.length; }
    get bookingPageCount() { return Math.max(1, Math.ceil(this.bookingCount / EVENT_PAGE_SIZE)); }
    get visibleBookings() {
        const start = (this.bookingCurrentPage - 1) * EVENT_PAGE_SIZE;
        return this.filteredBookings.slice(start, start + EVENT_PAGE_SIZE);
    }
    get bookingRangeLabel() {
        const count = this.bookingCount;
        const start = count ? (this.bookingCurrentPage - 1) * EVENT_PAGE_SIZE + 1 : 0;
        const end = Math.min(this.bookingCurrentPage * EVENT_PAGE_SIZE, count);
        return `Showing ${start}–${end} of ${count} bookings`;
    }
    get isFirstBookingPage() { return this.bookingCurrentPage <= 1; }
    get isLastBookingPage() { return this.bookingCurrentPage >= this.bookingPageCount; }
    get ticketEventOptions() {
        return [
            { label: 'All Events', value: 'ALL' },
            ...this.events.map((event) => ({ label: event.Name, value: event.Id }))
        ];
    }
    get ticketCreateEventOptions() {
        return this.events.map((event) => ({ label: event.Name, value: event.Id }));
    }
    get ticketStatusOptions() {
        return [
            { label: 'All Status', value: 'ALL' },
            ...TICKET_FILTER_STATUSES.map((value) => ({ label: value, value }))
        ];
    }
    get isEditingTicketType() { return Boolean(this.ticketTypeForm.Id); }
    get ticketModalTitle() { return this.isEditingTicketType ? 'Edit Ticket Type' : 'Add Ticket Type'; }
    get filteredTicketTypes() {
        const search = this.ticketTypeSearchTerm.trim().toLowerCase();
        return this.ticketTypes
            .filter((tier) =>
                (!search ||
                    String(tier.Event__r?.Name || '').toLowerCase().includes(search) ||
                    String(tier.Name || '').toLowerCase().includes(search)) &&
                (this.ticketEventFilter === 'ALL' || tier.Event__c === this.ticketEventFilter)
            )
            .map((tier) => this.prepareTicketType(tier))
            .filter((tier) =>
                this.ticketStatusFilter === 'ALL' || tier.inventoryStatus === this.ticketStatusFilter
            );
    }
    get ticketTypeCount() { return this.filteredTicketTypes.length; }
    get ticketPageCount() { return Math.max(1, Math.ceil(this.ticketTypeCount / EVENT_PAGE_SIZE)); }
    get visibleTicketTypes() {
        const start = (this.ticketCurrentPage - 1) * EVENT_PAGE_SIZE;
        return this.filteredTicketTypes.slice(start, start + EVENT_PAGE_SIZE);
    }
    get ticketRangeLabel() {
        const count = this.ticketTypeCount;
        const start = count ? (this.ticketCurrentPage - 1) * EVENT_PAGE_SIZE + 1 : 0;
        const end = Math.min(this.ticketCurrentPage * EVENT_PAGE_SIZE, count);
        return `Showing ${start}–${end} of ${count} ticket types`;
    }
    get isFirstTicketPage() { return this.ticketCurrentPage <= 1; }
    get isLastTicketPage() { return this.ticketCurrentPage >= this.ticketPageCount; }
    get lowInventoryRows() {
        return this.ticketTypes
            .map((tier) => this.prepareTicketType(tier))
            .filter((tier) => tier.inventoryStatus === 'Active' &&
                tier.availableQuantity > 0 && tier.availableQuantity <= 50);
    }
    get hasLowInventory() { return this.lowInventoryRows.length > 0; }
    get canCancelSelectedBooking() {
        return this.selectedBooking &&
            this.selectedBooking.Booking_Status__c !== 'Cancelled' &&
            this.selectedBooking.Booking_Status__c !== 'Waitlisted';
    }
    get managementCategoryOptions() {
        return [
            { label: 'All Categories', value: 'ALL' },
            ...this.categoryOptions
        ];
    }
    get managementStatusOptions() {
        return [
            { label: 'All Status', value: 'ALL' },
            ...EVENT_STATUSES.map((value) => ({ label: value, value }))
        ];
    }
    get filteredManagementEvents() {
        const search = this.manageSearchTerm.trim().toLowerCase();
        return this.events
            .filter((event) =>
                (!search || String(event.Name || '').toLowerCase().includes(search)) &&
                (this.manageCategoryFilter === 'ALL' ||
                    event.Event_Category__c === this.manageCategoryFilter) &&
                (this.manageStatusFilter === 'ALL' ||
                    event.Status__c === this.manageStatusFilter)
            )
            .map((event) => {
                const status = String(event.Status__c || 'unknown')
                    .toLowerCase().replace(/[^a-z]+/g, '-');
                return {
                    ...event,
                    managementStatusClass: `management-status-pill management-status-${status}`,
                    categoryThumbnailClass: `category-thumbnail badge-${String(event.Event_Category__c || 'technology')
                        .toLowerCase().replace(/[^a-z]+/g, '-')}`,
                    publishDisabled: event.Status__c !== 'Draft' || this.isBusy
                };
            });
    }
    get managementEventCount() { return this.filteredManagementEvents.length; }
    get managementPageCount() {
        return Math.max(1, Math.ceil(this.managementEventCount / EVENT_PAGE_SIZE));
    }
    get visibleManagementEvents() {
        const start = (this.manageCurrentPage - 1) * EVENT_PAGE_SIZE;
        return this.filteredManagementEvents.slice(start, start + EVENT_PAGE_SIZE);
    }
    get managementRangeLabel() {
        const count = this.managementEventCount;
        const start = count ? (this.manageCurrentPage - 1) * EVENT_PAGE_SIZE + 1 : 0;
        const end = Math.min(this.manageCurrentPage * EVENT_PAGE_SIZE, count);
        return `Showing ${start}–${end} of ${count} events`;
    }
    get isFirstManagementPage() { return this.manageCurrentPage <= 1; }
    get isLastManagementPage() { return this.manageCurrentPage >= this.managementPageCount; }
    get filteredEventCards() {
        return this.events.filter((event) =>
            this.matchesSearch(
                event.Name,
                event.Event_Category__c,
                event.Status__c,
                event.venueLabel,
                event.Description__c
            )
        );
    }
    get hasEventCards() { return this.filteredEventCards.length > 0; }
    get hasTicketTypes() { return Boolean(this.dashboard?.ticketTypes?.length); }
    get checkInRateLabel() { return `${Number(this.dashboard?.checkInPercentage || 0).toFixed(1)}%`; }
    get bookingTrendLabel() { return this.formatTrend(this.dashboard?.bookingTrendPercent); }
    get ticketTrendLabel() { return this.formatTrend(this.dashboard?.ticketTrendPercent); }
    get revenueTrendLabel() { return this.formatTrend(this.dashboard?.revenueTrendPercent); }
    get bookingTrendClass() { return this.trendClass(this.dashboard?.bookingTrendPercent); }
    get ticketTrendClass() { return this.trendClass(this.dashboard?.ticketTrendPercent); }
    get revenueTrendClass() { return this.trendClass(this.dashboard?.revenueTrendPercent); }
    get filteredLowInventory() {
        return (this.dashboard?.lowInventory || []).filter((item) =>
            this.matchesSearch(item.Name, item.Event__r?.Name)
        );
    }
    get filteredRiskBookings() {
        return (this.dashboard?.atRiskBookings || []).filter((booking) =>
            this.matchesSearch(
                booking.Attendee__r?.Name,
                booking.Attendee__r?.Email__c,
                booking.Event__r?.Name,
                booking.Risk_Level__c
            )
        );
    }
    get filteredRecentBookings() {
        return (this.dashboard?.recentBookings || []).filter((booking) =>
            this.matchesSearch(
                booking.Attendee__r?.Name,
                booking.Attendee__r?.Email__c,
                booking.Event__r?.Name,
                booking.Booking_Reference__c,
                booking.Id,
                booking.Booking_Status__c,
                booking.Event__r?.Event_Category__c
            )
        );
    }
    get visibleRecentBookings() {
        return this.showAllRecent
            ? this.filteredRecentBookings
            : this.filteredRecentBookings.slice(0, 5);
    }
    get hasRecentBookings() { return this.filteredRecentBookings.length > 0; }
    get waitlistCount() { return this.dashboard?.waitlistCount || 0; }
    get hasEventBookings() { return Boolean(this.dashboard?.eventBookings?.length); }
    get eventBookingCount() { return this.dashboard?.eventBookings?.length || 0; }
    get hasEventExpenses() { return Boolean(this.dashboard?.eventExpenses?.length); }
    get financialEventFilterValue() { return this.financialEventId || 'ALL'; }
    get financialEventOptions() {
        return [
            { label: 'All Events', value: 'ALL' },
            ...(this.financialDashboard?.events || []).map((event) => ({
                label: event.Name,
                value: event.Id
            }))
        ];
    }
    get financialKpiCards() {
        const revenue = this.financialDashboard?.revenue || {};
        return [
            { key: 'gross', label: 'Total Gross Revenue', value: Number(revenue.grossRevenue || 0), icon: 'utility:currency', tone: 'financial-indigo' },
            { key: 'successful', label: 'Successful Payments', value: Number(revenue.successTotal || 0), icon: 'utility:success', tone: 'financial-green' },
            { key: 'pending', label: 'Pending Payments', value: Number(revenue.pendingTotal || 0), icon: 'utility:clock', tone: 'financial-amber' },
            { key: 'failed', label: 'Failed & Refunded Payments', value: Number(revenue.failedTotal || 0) + Number(revenue.refundedTotal || 0), icon: 'utility:error', tone: 'financial-coral' },
            { key: 'expenses', label: 'Total Event Expenses', value: Number(revenue.expenseTotal || 0), icon: 'utility:money', tone: 'financial-blue' },
            { key: 'profit', label: 'Net Profit', value: Number(revenue.netProfit || 0), icon: 'utility:money', tone: 'financial-green' }
        ].map((card) => ({
            ...card,
            iconClass: `financial-kpi-icon ${card.tone}`
        }));
    }
    get financialProfitabilityRows() {
        const results = new Map(
            (this.financialDashboard?.revenue?.eventProfitability || [])
                .map((result) => [result.eventId, result])
        );
        return (this.financialDashboard?.events || [])
            .filter((event) =>
                (!this.financialEventId || event.Id === this.financialEventId) &&
                this.matchesSearch(event.Name, event.Status__c)
            )
            .map((event) => {
                const result = results.get(event.Id) || {};
                const target = Number(event.Sales_Target__c || 0);
                const achievement = Number(result.salesTargetProgress || 0);
                return {
                    ...event,
                    grossRevenue: Number(result.grossRevenue || 0),
                    expenseTotal: Number(result.expenseTotal || 0),
                    netProfit: Number(result.netProfit || 0),
                    target,
                    targetAchievement: `${achievement.toFixed(1)}%`,
                    targetBarStyle: `width:${Math.min(100, Math.max(0, achievement))}%;`
                };
            });
    }
    get hasFinancialProfitabilityRows() { return this.financialProfitabilityRows.length > 0; }
    get financialExpenseRows() {
        return (this.financialDashboard?.expenses || []).map((expense) => ({
            ...expense,
            eventName: expense.Event__r?.Name || 'Event'
        })).filter((expense) => this.matchesSearch(
            expense.eventName, expense.Name, expense.Category__c, expense.Amount__c
        ));
    }
    get hasFinancialExpenses() { return this.financialExpenseRows.length > 0; }
    get financialPaymentRows() {
        return (this.financialDashboard?.payments || []).map((payment) => {
            const statusClass = String(payment.Payment_Status__c || 'unknown')
                .toLowerCase().replace(/[^a-z]+/g, '-');
            return {
                ...payment,
                eventName: payment.Booking__r?.Event__r?.Name || 'Event',
                bookingReference: payment.Booking__r?.Booking_Reference__c || '—',
                transactionLabel: payment.Transaction_Id__c || payment.Id,
                statusClass: `payment-status payment-${statusClass}`
            };
        }).filter((payment) => this.matchesSearch(
            payment.eventName,
            payment.bookingReference,
            payment.transactionLabel,
            payment.Payment_Method__c,
            payment.Payment_Status__c,
            payment.Amount__c
        ));
    }
    get hasFinancialPayments() { return this.financialPaymentRows.length > 0; }
    get expenseBreakdown() {
        const totalsByCategory = new Map();
        for (const expense of this.dashboard?.eventExpenses || []) {
            const category = expense.Category__c || 'Other';
            const current = totalsByCategory.get(category) || 0;
            totalsByCategory.set(category, current + Number(expense.Amount__c || 0));
        }
        const total = [...totalsByCategory.values()].reduce((sum, amount) => sum + amount, 0);
        return [...totalsByCategory.entries()].map(([category, amount]) => ({
            category,
            amount,
            percentage: total ? Math.round((amount / total) * 100) : 0,
            barStyle: `width:${total ? (amount / total) * 100 : 0}%;`
        }));
    }
    get selectedEvent() {
        return this.events.find((event) => event.Id === this.selectedEventId) ||
            this.dashboard?.selectedEvent;
    }
    get selectedVenueName() {
        return this.selectedEvent?.Venue__r?.Name || 'Venue TBD';
    }
    get selectedVenueDetails() {
        const venue = this.selectedEvent?.Venue__r;
        return [venue?.Address__c, venue?.City__c].filter(Boolean).join(' · ') || 'Venue details unavailable';
    }
    get selectedVenueCapacityLabel() {
        const capacity = this.selectedEvent?.Venue__r?.Capacity__c;
        return capacity ? `${capacity} person venue capacity` : 'Venue capacity not specified';
    }
    get selectedEventDescription() {
        return this.selectedEvent?.Description__c || 'No event description has been added.';
    }
    get selectedEventDateLabel() {
        return this.formatEventDate(this.selectedEvent?.Event_Date__c, {
            year: 'numeric',
            month: 'short',
            day: '2-digit'
        }) || 'Date TBD';
    }
    get selectedEventTimeLabel() {
        return this.formatEventDate(this.selectedEvent?.Event_Date__c, {
            hour: '2-digit',
            minute: '2-digit'
        }) || 'Time TBD';
    }
    get featuredStatusLabel() {
        return this.selectedEvent?.Status__c || 'Unknown';
    }
    get featuredStatusClass() {
        return `featured-status status-${String(this.selectedEvent?.Status__c || 'unknown')
            .toLowerCase().replace(/[^a-z]+/g, '-')}`;
    }
    get donutSegments() {
        const colors = {
            Technology: '#5B5CE6',
            Music: '#10B981',
            Workshop: '#F59E0B',
            Business: '#EC6A91',
            Sports: '#3B82F6'
        };
        const categoryLabels = this.dashboard?.categoryLabels || [];
        const categoryCounts = this.dashboard?.categoryCounts || [];
        const filtered = categoryLabels
            .map((label, index) => ({ label, count: Number(categoryCounts[index] || 0) }))
            .filter((category) => !this.searchValue || category.label.toLowerCase().includes(this.searchValue));
        const total = filtered.reduce((sum, category) => sum + category.count, 0);
        const circumference = 2 * Math.PI * 67;
        let offset = 0;
        return filtered.map((category) => {
            const length = total ? (category.count / total) * circumference : 0;
            const segment = {
                ...category,
                color: colors[category.label] || '#8B93A7',
                dotStyle: `background-color:${colors[category.label] || '#8B93A7'};`,
                percentage: total ? ((category.count / total) * 100).toFixed(1) : '0.0',
                dashArray: `${length} ${circumference}`,
                dashOffset: `${-offset}`,
                tooltip: `${category.label}: ${category.count} bookings`
            };
            offset += length;
            return segment;
        });
    }
    get categoryTotal() {
        return this.donutSegments.reduce((sum, segment) => sum + segment.count, 0);
    }
    get chartGridLines() {
        const maxValue = this.chartScaleMaximum;
        return [30, 75, 120, 165].map((y, index) => ({
            id: `grid-${index}`,
            y,
            labelY: y - 3,
            value: Math.round(((165 - y) / 135) * maxValue)
        }));
    }
    get chartScaleMaximum() {
        const values = [
            ...(this.dashboard?.dailyBookings || []),
            ...(this.dashboard?.dailyCheckIns || [])
        ].map(Number);
        return Math.max(5, Math.ceil(Math.max(0, ...values) / 5) * 5);
    }
    get bookingChartPoints() {
        return this.makeLinePoints(this.dashboard?.dailyBookings || [], 'Bookings');
    }
    get checkInChartPoints() {
        return this.makeLinePoints(this.dashboard?.dailyCheckIns || [], 'Checked-In');
    }
    get bookingLinePath() { return this.makeSmoothPath(this.bookingChartPoints); }
    get checkInLinePath() { return this.makeSmoothPath(this.checkInChartPoints); }
    get ticketSalesBars() {
        const values = this.dashboard?.dailyTicketSales || [];
        const maxValue = Math.max(1, ...values.map(Number));
        return values.map((value, index) => {
            const height = Math.max(3, (Number(value || 0) / maxValue) * 104);
            const x = 25 + index * 56;
            return {
                key: `sales-${index}`,
                value,
                day: this.dashboard.dailyLabels[index],
                x,
                center: x + 17,
                y: 145 - height,
                height,
                labelY: Math.max(18, 138 - height)
            };
        });
    }

    async loadOrganizerEvents() {
        const requestId = this.dashboardRequestId + 1;
        this.dashboardRequestId = requestId;
        this.loading = true;
        this.errorMessage = undefined;
        try {
            const result = await getOrganizerEvents();
            if (requestId !== this.dashboardRequestId) {
                return;
            }
            this.events = (result || [])
                .map((event) => this.prepareEvent(event))
                .sort((left, right) => {
                    const leftTime = left.Event_Date__c ? new Date(left.Event_Date__c).getTime() : 0;
                    const rightTime = right.Event_Date__c ? new Date(right.Event_Date__c).getTime() : 0;
                    return leftTime - rightTime;
                });
            this.manageCurrentPage = Math.min(this.manageCurrentPage, this.managementPageCount);
        } catch (error) {
            if (requestId === this.dashboardRequestId) {
                this.errorMessage = error.body?.message || 'Organizer events could not be loaded.';
            }
        } finally {
            if (requestId === this.dashboardRequestId) {
                this.loading = false;
            }
        }
    }

    async loadAllBookings() {
        const requestId = this.bookingRequestId + 1;
        this.bookingRequestId = requestId;
        this.bookingLoading = true;
        this.bookingError = undefined;
        try {
            const result = await getAllBookings();
            if (requestId === this.bookingRequestId) {
                this.bookings = result || [];
                this.bookingCurrentPage = Math.min(
                    this.bookingCurrentPage,
                    this.bookingPageCount
                );
            }
        } catch (error) {
            if (requestId === this.bookingRequestId) {
                this.bookingError = error.body?.message || 'Bookings could not be loaded.';
            }
        } finally {
            if (requestId === this.bookingRequestId) {
                this.bookingLoading = false;
            }
        }
    }

    async loadAllTicketTypes() {
        const requestId = this.bookingRequestId + 1;
        this.bookingRequestId = requestId;
        this.ticketTypesLoading = true;
        this.ticketTypesError = undefined;
        try {
            const result = await getAllTicketTypes();
            if (requestId === this.bookingRequestId) {
                this.ticketTypes = result || [];
                this.ticketCurrentPage = Math.min(this.ticketCurrentPage, this.ticketPageCount);
            }
        } catch (error) {
            if (requestId === this.bookingRequestId) {
                this.ticketTypesError = error.body?.message || 'Ticket inventory could not be loaded.';
            }
        } finally {
            if (requestId === this.bookingRequestId) {
                this.ticketTypesLoading = false;
            }
        }
    }

    prepareTicketType(ticketType) {
        const availableQuantity = Number(ticketType.Available_Quantity__c || 0);
        const eventStatus = ticketType.Event__r?.Status__c;
        const eventSoldOut = eventStatus === 'Sold Out';
        const inventoryStatus = eventSoldOut || availableQuantity === 0
            ? 'Sold Out'
            : eventStatus === 'Published' && ticketType.Is_Active__c !== false
                ? 'Active'
                : 'Inactive';
        const canToggleActive = eventStatus === 'Published' && availableQuantity > 0;
        const statusClass = inventoryStatus.toLowerCase().replace(/[^a-z]+/g, '-');
        const categoryClass = String(ticketType.Event__r?.Event_Category__c || 'technology')
            .toLowerCase().replace(/[^a-z]+/g, '-');
        return {
            ...ticketType,
            availableQuantity,
            inventoryStatus,
            isToggleOn: inventoryStatus === 'Active',
            isToggleDisabled: !canToggleActive || this.isBusy,
            toggleLabel: inventoryStatus,
            inventoryStatusClass: `ticket-inventory-status ticket-inventory-${statusClass}`,
            categoryThumbnailClass: `category-thumbnail badge-${categoryClass}`
        };
    }

    prepareBooking(booking) {
        const bookingStatus = String(booking.Booking_Status__c || 'unknown')
            .toLowerCase().replace(/[^a-z]+/g, '-');
        const latestPayment = booking.Payments__r?.[0];
        const paymentStatus = String(latestPayment?.Payment_Status__c || 'not-paid')
            .toLowerCase().replace(/[^a-z]+/g, '-');
        const paymentStatusLabel = latestPayment?.Payment_Status__c || 'Not Paid';
        return {
            ...booking,
            attendeeName: booking.Attendee__r?.Name || 'Guest',
            attendeeEmail: booking.Attendee__r?.Email__c || '—',
            attendeePhone: booking.Attendee__r?.Phone__c || '—',
            eventName: booking.Event__r?.Name || 'Event',
            tierName: booking.Ticket_Type__r?.Name || '—',
            bookingStatusClass: `booking-status-pill booking-status-${bookingStatus}`,
            paymentStatusClass: `booking-payment-pill booking-payment-${paymentStatus}`,
            paymentStatusLabel,
            latestPayment,
            paymentTransactionLabel: latestPayment?.Transaction_Id__c || '—',
            ticketRows: booking.Tickets__r || []
        };
    }

    async loadFinancialDashboard() {
        const requestId = this.dashboardRequestId + 1;
        this.dashboardRequestId = requestId;
        this.loading = true;
        this.errorMessage = undefined;
        this.financialDashboard = undefined;
        try {
            const result = await getFinancialDashboardData({
                eventId: this.financialEventId || null
            });
            if (requestId === this.dashboardRequestId) {
                this.financialDashboard = result;
            }
        } catch (error) {
            if (requestId === this.dashboardRequestId) {
                this.errorMessage = error.body?.message ||
                    'Financial intelligence could not be loaded.';
            }
        } finally {
            if (requestId === this.dashboardRequestId) {
                this.loading = false;
            }
        }
    }

    async loadDashboard(eventId = this.selectedEventId) {
        const requestId = this.dashboardRequestId + 1;
        this.dashboardRequestId = requestId;
        this.loading = true;
        this.errorMessage = undefined;
        try {
            const result = await getDashboardData({ eventId });
            if (requestId !== this.dashboardRequestId) {
                return;
            }
            const checkedInBookingIds = new Set(
                (result.checkedInBookingIds || []).map((bookingId) => String(bookingId))
            );
            this.events = (result.events || [])
                .map((event) => this.prepareEvent(event))
                .sort((left, right) => {
                    const leftTime = left.Event_Date__c ? new Date(left.Event_Date__c).getTime() : 0;
                    const rightTime = right.Event_Date__c ? new Date(right.Event_Date__c).getTime() : 0;
                    return leftTime - rightTime;
                });
            this.dashboard = {
                ...result,
                selectedEvent: this.events.find((event) => event.Id === result.selectedEventId) ||
                    (result.selectedEvent ? this.prepareEvent(result.selectedEvent) : undefined),
                lowInventory: (result.lowInventory || []).map((tier) => ({
                    ...tier,
                    inventoryClass: Number(tier.Available_Quantity__c || 0) <= 2
                        ? 'inventory-badge inventory-critical'
                        : 'inventory-badge'
                })),
                atRiskBookings: (result.atRiskBookings || []).map((booking) => ({
                    ...booking,
                    riskClass: `risk-badge risk-${(booking.Risk_Level__c || '').toLowerCase()}`,
                    reminderClass: `reminder-state${booking.Reminder_Confirmed__c ? ' reminder-confirmed' : ''}`,
                    reminderLabel: booking.Reminder_Confirmed__c ? 'Confirmed' : 'Not confirmed',
                    reminderSent: false
                })),
                recentBookings: (result.recentBookings || []).map((booking) => {
                    const checkedIn = checkedInBookingIds.has(String(booking.Id));
                    const statusLabel = checkedIn ? 'Checked-In' : booking.Booking_Status__c;
                    const attendeeName = booking.Attendee__r?.Name || 'Guest';
                    return {
                        ...booking,
                        attendeeName,
                        attendeeEmail: booking.Attendee__r?.Email__c || '',
                        eventName: booking.Event__r?.Name || 'Event',
                        initials: this.getInitials(attendeeName),
                        statusLabel,
                        statusClass: `status-pill status-${statusLabel.toLowerCase().replace(/[^a-z]+/g, '-')}`
                    };
                }),
                ticketTypes: (result.ticketTypes || []).map((ticketType) => {
                    const total = Number(ticketType.Total_Quantity__c || 0);
                    const available = Number(ticketType.Available_Quantity__c || 0);
                    const sold = Math.max(0, total - available);
                    return {
                        ...ticketType,
                        totalQuantity: total,
                        availableQuantity: available,
                        soldQuantity: sold,
                        inventoryPercent: total ? Math.min(100, (sold / total) * 100) : 0,
                        inventoryStyle: `width:${total ? Math.min(100, (sold / total) * 100) : 0}%;`
                    };
                }),
                eventBookings: (result.eventBookings || []).map((booking) => {
                    const attendeeName = booking.Attendee__r?.Name || 'Guest';
                    const checkedIn = checkedInBookingIds.has(String(booking.Id));
                    const statusLabel = checkedIn ? 'Checked-In' : booking.Booking_Status__c;
                    return {
                        ...booking,
                        attendeeName,
                        attendeeEmail: booking.Attendee__r?.Email__c || '',
                        ticketTypeName: booking.Ticket_Type__r?.Name || 'Ticket',
                        initials: this.getInitials(attendeeName),
                        statusLabel,
                        statusClass: `status-pill status-${String(statusLabel || '')
                            .toLowerCase().replace(/[^a-z]+/g, '-')}`
                    };
                })
            };
            this.selectedEventId = result.selectedEventId || eventId || undefined;
        } catch (error) {
            if (requestId === this.dashboardRequestId) {
                this.errorMessage = error.body?.message || 'Organizer insights could not be loaded.';
            }
        } finally {
            if (requestId === this.dashboardRequestId) {
                this.loading = false;
            }
        }
    }

    matchesSearch(...values) {
        return !this.searchValue || values.some((value) =>
            String(value || '').toLowerCase().includes(this.searchValue)
        );
    }

    formatTrend(value) {
        if (value === null || value === undefined) {
            return 'New this week';
        }
        const trend = Number(value);
        return `${trend > 0 ? '+' : ''}${trend.toFixed(1)}% vs last week`;
    }

    trendClass(value) {
        return `trend-label${Number(value) < 0 ? ' trend-down' : ''}`;
    }

    getInitials(name) {
        return String(name || 'Guest')
            .trim()
            .split(/\s+/)
            .slice(0, 2)
            .map((part) => part.charAt(0).toUpperCase())
            .join('');
    }

    prepareEvent(event) {
        const eventTime = event.Event_Date__c ? new Date(event.Event_Date__c) : null;
        const validDate = eventTime && !Number.isNaN(eventTime.getTime());
        const totalCapacity = Number(event.Total_Capacity__c || 0);
        const availableTickets = event.Available_Tickets__c === null ||
            event.Available_Tickets__c === undefined
            ? totalCapacity
            : Number(event.Available_Tickets__c);
        const ticketsSold = Math.max(0, Math.min(totalCapacity, totalCapacity - availableTickets));
        const capacityPercent = totalCapacity ? (ticketsSold / totalCapacity) * 100 : 0;
        const categoryClass = String(event.Event_Category__c || 'event')
            .toLowerCase()
            .replace(/[^a-z]+/g, '-');
        const statusClass = String(event.Status__c || 'unknown')
            .toLowerCase()
            .replace(/[^a-z]+/g, '-');
        const dateLabel = validDate
            ? new Intl.DateTimeFormat(undefined, {
                year: 'numeric',
                month: 'short',
                day: 'numeric'
            }).format(eventTime)
            : 'Date TBD';
        const timeLabel = validDate
            ? new Intl.DateTimeFormat(undefined, {
                hour: '2-digit',
                minute: '2-digit'
            }).format(eventTime)
            : 'Time TBD';
        return {
            ...event,
            totalCapacity,
            ticketsSold,
            availableTickets,
            dateLabel,
            timeLabel,
            dashboardActionLabel: `View Event Dashboard for ${event.Name}`,
            capacityLabel: `${ticketsSold} / ${totalCapacity} sold`,
            capacityPercent,
            capacityStyle: `width:${capacityPercent}%;`,
            venueLabel: [event.Venue__r?.Name, event.Venue__r?.City__c].filter(Boolean).join(' · ') || 'Venue TBD',
            venueDetails: [event.Venue__r?.Address__c, event.Venue__r?.City__c]
                .filter(Boolean).join(' · ') || 'Venue details unavailable',
            categoryBadgeClass: `event-category-badge badge-${categoryClass}`,
            statusBadgeClass: `event-status-badge status-${statusClass}`
        };
    }

    formatEventDate(value, options) {
        if (!value) {
            return '';
        }
        const parsedDate = new Date(value);
        return Number.isNaN(parsedDate.getTime())
            ? ''
            : new Intl.DateTimeFormat(undefined, options).format(parsedDate);
    }

    makeLinePoints(values, seriesLabel) {
        const entries = this.dashboard?.dailyLabels || [];
        const scaleMaximum = this.chartScaleMaximum;
        return entries.map((label, index) => {
            const value = Number(values[index] || 0);
            const x = entries.length < 2 ? 350 : 48 + (index * 100);
            const y = 165 - (value / scaleMaximum) * 135;
            return {
                key: `${seriesLabel}-${index}`,
                x,
                y: Number(y.toFixed(2)),
                label,
                value,
                tooltip: `${label}: ${value} ${seriesLabel.toLowerCase()}`
            };
        });
    }

    makeSmoothPath(points) {
        if (!points.length) {
            return '';
        }
        return points.reduce((path, point, index) => {
            if (index === 0) {
                return `M ${point.x} ${point.y}`;
            }
            const previous = points[index - 1];
            const controlOffset = (point.x - previous.x) / 3;
            return `${path} C ${previous.x + controlOffset} ${previous.y}, ${point.x - controlOffset} ${point.y}, ${point.x} ${point.y}`;
        }, '');
    }

    openEventModal() {
        this.editingEventId = undefined;
        this.form = { ...EMPTY_EVENT_FORM };
        this.ticketTiers = DEFAULT_TICKET_TIERS.map((tier) => this.prepareTier(tier));
        this.deletedTierIds = [];
        this.capacityManuallyOverridden = false;
        this.basePriceManuallyOverridden = false;
        this.recalculateEventPricing();
        this.formError = undefined;
        this.showEventModal = true;
    }

    closeEventModal() {
        this.showEventModal = false;
        this.editingEventId = undefined;
        this.form = { ...EMPTY_EVENT_FORM };
        this.ticketTiers = [];
        this.deletedTierIds = [];
        this._openCreateEvent = false;
        this.dispatchEvent(new CustomEvent('createeventclose'));
    }

    openExpenseModal() {
        this.expenseForm = {
            ...EMPTY_EXPENSE_FORM,
            eventId: this.isFinancialView ? this.financialEventId : this.selectedEventId
        };
        this.formError = undefined;
        this.showExpenseModal = true;
    }

    closeExpenseModal() {
        this.showExpenseModal = false;
    }

    handleFormChange(event) {
        const field = event.currentTarget.dataset.field;
        this.form = { ...this.form, [field]: event.detail.value };
        if (field === 'totalCapacity') {
            this.capacityManuallyOverridden = true;
        } else if (field === 'basePrice') {
            this.basePriceManuallyOverridden = true;
        }
    }

    prepareTier(tier) {
        this.nextTierKey += 1;
        return {
            key: tier.Id || `tier-${this.nextTierKey}`,
            Id: tier.Id,
            Name: tier.Name || '',
            Price__c: tier.Price__c ?? '',
            Total_Quantity__c: tier.Total_Quantity__c ?? '',
            Available_Quantity__c: tier.Available_Quantity__c
        };
    }

    handleTierChange(event) {
        const { index, field } = event.currentTarget.dataset;
        this.ticketTiers = this.ticketTiers.map((tier, tierIndex) =>
            tierIndex === Number(index)
                ? { ...tier, [field]: event.detail.value }
                : tier
        );
        this.recalculateEventPricing();
    }

    addTicketTier() {
        this.ticketTiers = [
            ...this.ticketTiers,
            this.prepareTier({ Name: '', Price__c: '', Total_Quantity__c: '' })
        ];
        this.recalculateEventPricing();
    }

    removeTicketTier(event) {
        const index = Number(event.currentTarget.dataset.index);
        const removedTier = this.ticketTiers[index];
        if (removedTier?.Id) {
            this.deletedTierIds = [...this.deletedTierIds, removedTier.Id];
        }
        this.ticketTiers = this.ticketTiers.filter((_, tierIndex) => tierIndex !== index);
        this.recalculateEventPricing();
    }

    recalculateEventPricing() {
        const quantities = this.ticketTiers.map((tier) => Number(tier.Total_Quantity__c || 0));
        const prices = this.ticketTiers
            .map((tier) => Number(tier.Price__c))
            .filter((price) => Number.isFinite(price) && price >= 0);
        if (!this.capacityManuallyOverridden) {
            this.form = {
                ...this.form,
                totalCapacity: quantities.reduce((total, quantity) => total + quantity, 0)
            };
        }
        if (!this.basePriceManuallyOverridden && prices.length) {
            this.form = {
                ...this.form,
                basePrice: Math.min(...prices)
            };
        }
    }

    useTierQuantityCapacity() {
        this.capacityManuallyOverridden = false;
        this.recalculateEventPricing();
    }

    useLowestTierPrice() {
        this.basePriceManuallyOverridden = false;
        this.recalculateEventPricing();
    }

    handleVenueChange(event) {
        this.form = { ...this.form, venueId: event.detail.recordId };
    }

    handleExpenseFormChange(event) {
        this.expenseForm = {
            ...this.expenseForm,
            [event.currentTarget.dataset.field]: event.detail.value
        };
    }

    handleExpenseEventChange(event) {
        this.expenseForm = { ...this.expenseForm, eventId: event.detail.recordId };
    }

    handleFinancialEventChange(event) {
        this.financialEventId = event.detail.value === 'ALL' ? undefined : event.detail.value;
        this.loadFinancialDashboard();
    }

    handleManagementSearchChange(event) {
        this.manageSearchTerm = event.detail.value || '';
        this.manageCurrentPage = 1;
    }

    handleTicketSearchChange(event) {
        this.ticketTypeSearchTerm = event.detail.value || '';
        this.ticketCurrentPage = 1;
    }

    handleTicketEventFilterChange(event) {
        this.ticketEventFilter = event.detail.value;
        this.ticketCurrentPage = 1;
    }

    handleTicketStatusFilterChange(event) {
        this.ticketStatusFilter = event.detail.value;
        this.ticketCurrentPage = 1;
    }

    previousTicketPage() {
        this.ticketCurrentPage = Math.max(1, this.ticketCurrentPage - 1);
    }

    nextTicketPage() {
        this.ticketCurrentPage = Math.min(this.ticketPageCount, this.ticketCurrentPage + 1);
    }

    refreshTicketTypes() {
        this.loadAllTicketTypes();
        this.loadOrganizerEvents();
    }

    openNewTicketTypeModal() {
        this.ticketTypeForm = { ...EMPTY_TICKET_FORM };
        this.ticketTypeFormError = undefined;
        this.showTicketTypeModal = true;
    }

    openEditTicketTypeModal(event) {
        const ticketType = this.ticketTypes.find(
            (tier) => tier.Id === event.currentTarget.dataset.ticketTypeId
        );
        if (!ticketType) {
            this.showToast('Ticket type unavailable', 'Refresh inventory and try again.', 'error');
            return;
        }
        this.ticketTypeForm = {
            Id: ticketType.Id,
            Event__c: ticketType.Event__c,
            Name: ticketType.Name,
            Price__c: ticketType.Price__c,
            Total_Quantity__c: ticketType.Total_Quantity__c,
            Is_Active__c: ticketType.Is_Active__c !== false
        };
        this.ticketTypeFormError = undefined;
        this.showTicketTypeModal = true;
    }

    closeTicketTypeModal() {
        this.showTicketTypeModal = false;
        this.ticketTypeForm = { ...EMPTY_TICKET_FORM };
        this.ticketTypeFormError = undefined;
    }

    handleTicketTypeFormChange(event) {
        const field = event.currentTarget.dataset.field;
        this.ticketTypeForm = {
            ...this.ticketTypeForm,
            [field]: field === 'Is_Active__c'
                ? event.detail.checked
                : event.detail.value
        };
    }

    handleTicketTypeEventChange(event) {
        this.ticketTypeForm = {
            ...this.ticketTypeForm,
            Event__c: event.detail.value
        };
    }

    async saveTicketTypeRecord() {
        this.ticketTypeFormError = undefined;
        const inputs = [...this.template.querySelectorAll('.ticket-type-modal lightning-input, .ticket-type-modal lightning-combobox')];
        if (inputs.some((input) => !input.reportValidity())) {
            return;
        }
        this.ticketTypeSaving = true;
        const wasEditing = this.isEditingTicketType;
        try {
            await saveTicketType({
                ticketType: {
                    Id: this.ticketTypeForm.Id,
                    Event__c: this.ticketTypeForm.Event__c,
                    Name: this.ticketTypeForm.Name,
                    Price__c: Number(this.ticketTypeForm.Price__c),
                    Total_Quantity__c: Number(this.ticketTypeForm.Total_Quantity__c),
                    Is_Active__c: this.ticketTypeForm.Is_Active__c
                }
            });
            this.closeTicketTypeModal();
            await Promise.all([this.loadAllTicketTypes(), this.loadOrganizerEvents()]);
            this.showToast(
                wasEditing ? 'Ticket type updated' : 'Ticket type saved',
                'Ticket inventory and event capacity have been updated.',
                'success'
            );
        } catch (error) {
            this.ticketTypeFormError = error.body?.message || 'The ticket type could not be saved.';
        } finally {
            this.ticketTypeSaving = false;
        }
    }

    async handleTicketTypeToggle(event) {
        const ticketType = this.ticketTypes.find(
            (tier) => tier.Id === event.currentTarget.dataset.ticketTypeId
        );
        if (!ticketType) {
            this.showToast('Ticket type unavailable', 'Refresh inventory and try again.', 'error');
            return;
        }
        this.isBusy = true;
        try {
            await saveTicketType({
                ticketType: {
                    Id: ticketType.Id,
                    Event__c: ticketType.Event__c,
                    Name: ticketType.Name,
                    Price__c: ticketType.Price__c,
                    Total_Quantity__c: ticketType.Total_Quantity__c,
                    Is_Active__c: event.detail.checked
                }
            });
            await Promise.all([this.loadAllTicketTypes(), this.loadOrganizerEvents()]);
            this.showToast(
                event.detail.checked ? 'Ticket type activated' : 'Ticket type deactivated',
                `${ticketType.Name} inventory status was updated.`,
                'success'
            );
        } catch (error) {
            this.showToast('Could not update ticket type', error.body?.message || 'Try again later.', 'error');
        } finally {
            this.isBusy = false;
        }
    }

    viewLowInventoryTier(event) {
        const ticketType = this.ticketTypes.find(
            (tier) => tier.Id === event.currentTarget.dataset.ticketTypeId
        );
        if (!ticketType) {
            return;
        }
        this.ticketTypeSearchTerm = ticketType.Name;
        this.ticketEventFilter = ticketType.Event__c;
        this.ticketStatusFilter = 'ALL';
        this.ticketCurrentPage = 1;
        Promise.resolve().then(() => {
            this.template.querySelector('.ticket-inventory-table-card')
                ?.scrollIntoView({ behavior: 'smooth', block: 'start' });
        });
    }

    handleManagementCategoryChange(event) {
        this.manageCategoryFilter = event.detail.value;
        this.manageCurrentPage = 1;
    }

    handleManagementStatusChange(event) {
        this.manageStatusFilter = event.detail.value;
        this.manageCurrentPage = 1;
    }

    handleBookingSearchChange(event) {
        this.bookingSearchTerm = event.detail.value || '';
        this.bookingCurrentPage = 1;
    }

    handleBookingEventChange(event) {
        this.bookingEventFilter = event.detail.value;
        this.bookingCurrentPage = 1;
    }

    handleBookingStatusChange(event) {
        this.bookingStatusFilter = event.detail.value;
        this.bookingCurrentPage = 1;
    }

    previousBookingPage() {
        this.bookingCurrentPage = Math.max(1, this.bookingCurrentPage - 1);
    }

    nextBookingPage() {
        this.bookingCurrentPage = Math.min(this.bookingPageCount, this.bookingCurrentPage + 1);
    }

    refreshBookings() {
        this.loadAllBookings();
        this.loadOrganizerEvents();
    }

    handleViewBooking(event) {
        const booking = this.bookings.find(
            (item) => item.Id === event.currentTarget.dataset.bookingId
        );
        if (booking) {
            this.selectedBooking = this.prepareBooking(booking);
            this.showBookingDetailsModal = true;
        }
    }

    stopModalClick(event) {
        event.stopPropagation();
    }

    closeBookingDetails() {
        this.showBookingDetailsModal = false;
        this.selectedBooking = undefined;
    }

    async handleCancelBooking() {
        const confirmed = await LightningConfirm.open({
            label: 'Cancel booking',
            message: `Cancel booking ${this.selectedBooking?.Booking_Reference__c || ''}? Successful payments will be marked refunded.`,
            variant: 'headerless'
        });
        if (!confirmed) {
            return;
        }
        this.isBusy = true;
        try {
            await cancelBooking({ bookingId: this.selectedBooking.Id });
            this.closeBookingDetails();
            await this.loadAllBookings();
            this.showToast('Booking cancelled', 'The booking status and any successful payment were updated.', 'success');
        } catch (error) {
            this.showToast('Could not cancel booking', error.body?.message || 'Try again later.', 'error');
        } finally {
            this.isBusy = false;
        }
    }

    previousManagementPage() {
        this.manageCurrentPage = Math.max(1, this.manageCurrentPage - 1);
    }

    nextManagementPage() {
        this.manageCurrentPage = Math.min(this.managementPageCount, this.manageCurrentPage + 1);
    }

    openCreateEventFromManagement() {
        this.openEventModal();
    }

    async handleEditEvent(event) {
        const selectedEvent = this.events.find(
            (item) => item.Id === event.currentTarget.dataset.eventId
        );
        if (!selectedEvent) {
            this.showToast('Event unavailable', 'Refresh the table and try again.', 'error');
            return;
        }
        this.isBusy = true;
        try {
            const tiers = await getEventTicketTiers({ eventId: selectedEvent.Id });
            this.editingEventId = selectedEvent.Id;
            this.form = {
                ...EMPTY_EVENT_FORM,
                eventName: selectedEvent.Name || '',
                venueId: selectedEvent.Venue__c,
                category: selectedEvent.Event_Category__c || 'Technology',
                eventDate: selectedEvent.Event_Date__c || '',
                totalCapacity: selectedEvent.Total_Capacity__c ?? '',
                basePrice: selectedEvent.Base_Price__c ?? '',
                salesTarget: selectedEvent.Sales_Target__c ?? ''
            };
            this.ticketTiers = (tiers || []).map((tier) => this.prepareTier(tier));
            this.deletedTierIds = [];
            this.capacityManuallyOverridden = false;
            this.basePriceManuallyOverridden = false;
            this.recalculateEventPricing();
            this.formError = undefined;
            this.showEventModal = true;
        } catch (error) {
            this.showToast('Could not load ticket tiers', error.body?.message || 'Try again later.', 'error');
        } finally {
            this.isBusy = false;
        }
    }

    async handlePublishEvent(event) {
        const eventId = event.currentTarget.dataset.eventId;
        this.isBusy = true;
        try {
            await publishEvent({ eventId });
            await this.loadOrganizerEvents();
            this.showToast('Event published', 'The event is now published.', 'success');
        } catch (error) {
            this.showToast('Could not publish event', error.body?.message || 'Try again later.', 'error');
        } finally {
            this.isBusy = false;
        }
    }

    async handleDeleteEvent(event) {
        const eventId = event.currentTarget.dataset.eventId;
        const selectedEvent = this.events.find((item) => item.Id === eventId);
        const confirmed = await LightningConfirm.open({
            label: 'Delete event',
            message: `Delete "${selectedEvent?.Name || 'this event'}"? This cannot be undone. Events with booking or ticket history cannot be deleted.`,
            variant: 'headerless'
        });
        if (!confirmed) {
            return;
        }
        this.isBusy = true;
        try {
            await deleteEventRecord({ eventId });
            await this.loadOrganizerEvents();
            this.showToast('Event deleted', 'The event and its non-transactional records were removed.', 'success');
        } catch (error) {
            this.showToast('Could not delete event', error.body?.message || 'Try again later.', 'error');
        } finally {
            this.isBusy = false;
        }
    }

    handleEventCardClick(event) {
        this.selectDashboardEvent(event.currentTarget.dataset.eventId);
    }

    handleBackToEvents() {
        this.selectedEventId = undefined;
        this.dashboard = undefined;
        this.errorMessage = undefined;
        this.loadOrganizerEvents();
    }

    selectDashboardEvent(eventId) {
        if (!eventId || eventId === this.selectedEventId) {
            return;
        }
        this.selectedEventId = eventId;
        this.dashboard = undefined;
        this.showAllRecent = false;
        this.loadDashboard(eventId);
    }

    toggleRecentBookings() {
        this.showAllRecent = !this.showAllRecent;
    }

    async saveEvent() {
        this.formError = undefined;
        const formElements = [...this.template.querySelectorAll('lightning-input, lightning-combobox')];
        if (formElements.some((element) => !element.reportValidity()) ||
            this.ticketTiers.length === 0) {
            if (this.ticketTiers.length === 0) {
                this.formError = 'Add at least one ticket tier.';
            }
            return;
        }
        const invalidTier = this.ticketTiers.some((tier) =>
            !String(tier.Name || '').trim() ||
            tier.Price__c === '' ||
            Number(tier.Price__c) < 0 ||
            tier.Total_Quantity__c === '' ||
            Number(tier.Total_Quantity__c) <= 0
        );
        if (invalidTier) {
            this.formError = 'Each ticket tier needs a name, a valid price, and a quantity greater than zero.';
            return;
        }
        this.isBusy = true;
        const wasEditing = this.isEditingEvent;
        try {
            await saveEventWithTiers({
                eventRecord: {
                    Id: this.editingEventId,
                    Name: this.form.eventName,
                    Venue__c: this.form.venueId,
                    Event_Category__c: this.form.category,
                    Event_Date__c: this.form.eventDate,
                    Total_Capacity__c: Number(this.form.totalCapacity),
                    Base_Price__c: Number(this.form.basePrice),
                    Sales_Target__c: this.form.salesTarget === ''
                        ? null
                        : Number(this.form.salesTarget)
                },
                ticketTiers: this.ticketTiers.map((tier) => ({
                    Id: tier.Id,
                    Name: tier.Name.trim(),
                    Price__c: Number(tier.Price__c),
                    Total_Quantity__c: Number(tier.Total_Quantity__c)
                })),
                deletedTierIds: this.deletedTierIds
            });
            this.closeEventModal();
            this.showToast(
                wasEditing ? 'Event updated' : 'Event saved as draft',
                wasEditing
                    ? 'Your event and ticket tiers have been updated.'
                    : 'Your event and ticket tiers are ready to review.',
                'success'
            );
            this.selectedEventId = undefined;
            this.dashboard = undefined;
            await this.loadOrganizerEvents();
        } catch (error) {
            this.formError = error.body?.message || 'The event could not be saved.';
        } finally {
            this.isBusy = false;
        }
    }

    async saveExpense() {
        this.formError = undefined;
        const formElements = [...this.template.querySelectorAll('.expense-modal lightning-input, .expense-modal lightning-combobox')];
        if (formElements.some((element) => !element.reportValidity())) {
            return;
        }
        this.isBusy = true;
        try {
            await createExpense({
                eventId: this.expenseForm.eventId,
                expenseName: this.expenseForm.expenseName,
                category: this.expenseForm.category,
                amount: this.expenseForm.amount === '' ? null : Number(this.expenseForm.amount)
            });
            this.showExpenseModal = false;
            this.showToast('Expense recorded', 'Event profitability has been updated.', 'success');
            if (this.isFinancialView) {
                await this.loadFinancialDashboard();
            } else {
                await this.loadDashboard();
            }
        } catch (error) {
            this.formError = error.body?.message || 'The expense could not be saved.';
        } finally {
            this.isBusy = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
