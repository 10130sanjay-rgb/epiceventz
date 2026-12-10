declare module "@salesforce/apex/EpicEventzCatalogController.getPublishedEvents" {
  export default function getPublishedEvents(param: {category: any, city: any, maxPrice: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzCatalogController.getEventDetails" {
  export default function getEventDetails(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzCatalogController.getTicketTypes" {
  export default function getTicketTypes(param: {eventId: any}): Promise<any>;
}
declare module "@salesforce/apex/EpicEventzCatalogController.getRecommendations" {
  export default function getRecommendations(param: {attendeeId: any}): Promise<any>;
}
