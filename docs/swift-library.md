# Kaštan Swift Library

[← Documentation](README.md)

The Swift package exports the `Kastan` library product used by the CLI, macOS app, and MCP server. It requires
Swift 6.3 or newer and declares macOS 12 as its minimum Apple-platform deployment target.

## Package Dependency

Use this dependency to accept compatible `0.11.x` releases.

```swift
dependencies: [
    .package(
        url: "https://github.com/Glutexo/kastan.git",
        .upToNextMinor(from: "0.11.0")
    ),
]
```

Add the library product to your target.

```swift
.target(
    name: "MyTarget",
    dependencies: [
        .product(name: "Kastan", package: "kastan"),
    ]
)
```

To build and test a local checkout, run these commands from the package root.

```sh
swift build
swift test
```

## Upgrading from 0.10.x

Version 0.11.0 exports only the `Kastan` library. Its Swift API is unchanged from 0.10.9.
Keep `import Kastan` and your existing product dependency. If your version range stops before
0.11.0, update it as shown above and resolve the package again.

The `kastan` executable has moved to [kastan-cli](https://github.com/Glutexo/kastan-cli).
If you ran `swift run kastan` here, run `swift run kastan-cli` in that repository instead.
For the [macOS app](https://github.com/Glutexo/kastan-macos) and
[MCP server](https://github.com/Glutexo/kastan-mcp), use their own repositories and releases.

## Example

```swift
import Kastan

let dataSource = IDOSDataSource()
let timetable = try dataSource.resolveTimetable("odis")
let request = TransitConnectionRequest(
    timetable: timetable,
    from: "Frýdek,Na Veselé",
    to: "Ostrava,Hrabůvka,Benzina",
    serviceDate: TransitDate(year: 2026, month: 7, day: 17),
    serviceTime: TransitTime(hour: 16, minute: 0),
    isArrival: true,
    onlyDirect: true,
    via: ["Místek,Anenská"],
    transportModeFilter: .init(
        operation: .only,
        modes: [.regionalTrain, .longDistanceBus]
    ),
    maxTransfers: 0,
    minimumTransferTime: 10,
    maximumTransferTime: 360,
    maximumWalkingTime: 45,
    maximumCityWalkingTime: 20,
    walkToNearbyStops: true,
    sameNameWalkingTransfersOnly: false,
    wheelchairAccessibleConnectionsOnly: true,
    lowFloorConnectionsOnly: true,
    preferTrainsOverBuses: true,
    trainConnectionsForWheelchairPassengers: true,
    trainConnectionsForPassengersWithChildren: true,
    connectionsForPassengersWithBicycles: true,
    preferBusyRoutes: true,
    resultLimit: 8
)

let connections = try await dataSource.findConnections(request: request)
let calendar = try await dataSource.connectionCalendar(
    for: connections[0],
    timetable: timetable,
    language: .czech
)
let pdf = try await dataSource.connectionPDF(
    for: connections[0],
    timetable: timetable,
    language: .czech
)
let stations = try await dataSource.searchStations(prefix: "Svinov", timetable: timetable)

let departuresRequest = TransitDeparturesRequest(
    timetable: timetable,
    station: "Ostrava,Hrabůvka,Benzina",
    serviceTime: TransitTime(hour: 16, minute: 0)
)
let departures = try await dataSource.findDepartures(request: departuresRequest)
let service = try await dataSource.serviceDetail(
    id: departures[0].id,
    timetable: timetable,
    language: .czech
)
let serviceInformation = service.serviceInformation
let firstInformationCategory = serviceInformation.first?.category
let firstInformationText = serviceInformation.first?.displayText
let validity = try await dataSource.timetableValidity(for: service.timetable, language: .czech)
let operatingDays = try await dataSource.serviceDateLimits(for: service, language: .czech)
let selectedDayStatus = operatingDays.status(on: operatingDays.referenceServiceDate)
let serviceCalendar = try await dataSource.serviceCalendar(for: service, language: .czech)
let servicePDF = try await dataSource.servicePDF(for: service, language: .czech)

let municipality = try dataSource.resolveStationTimetableMunicipality(
    "Frýdek-Místek",
    timetable: timetable
)
let lines = try await dataSource.searchStationTimetableLines(
    prefix: "301",
    timetable: timetable,
    municipality: municipality
)
let stationTimetable = try await dataSource.findStationTimetable(
    request: TransitStationTimetableRequest(
        timetable: timetable,
        municipality: municipality,
        line: lines[0].text,
        from: lines[0].from!,
        to: lines[0].to!,
        serviceDate: TransitDate(year: 2026, month: 7, day: 17),
        wholeWeek: true
    ),
    language: .english
)

let aliasFile = StopAliasFile()
var aliases = try aliasFile.load()
try aliases.upsert(
    StopAlias(
        name: "work",
        station: "Ostrava,Hrabůvka,Benzina",
        timetable: timetable
    )
)
try aliasFile.save(aliases)
```

## Data Sources and Public API

New integrations should depend on the complete `TransitDataSource` protocol or on the narrow capability protocols
needed by their interface:

- `TransitDataSourceDescribing` supplies a `TransitDataSourceDescriptor` with the provider's stable
  `TransitDataSourceID`, display name, and advertised `TransitDataSourceCapability` values.
- `TransitTimetableProviding` owns the provider's timetable catalog and resolves user-facing timetable values.
- `TransitPlaceSearching`, `TransitConnectionSearching`, `TransitDepartureBoardProviding`, and
  `TransitStationTimetableProviding` cover suggestions and the three search surfaces.
- `TransitStationTimetableDepartureResolving` lets a provider interpret one of its own rendered timetable values
  and return the corresponding station-board page, request, civil date, and local time.
- `TransitServiceDetailProviding`, `TransitConnectionExporting`, `TransitServiceExporting`, and
  `TransitConnectionEmailSending` cover service metadata, native exports, and provider-generated email.

The complete protocol composes all of these facets. Default implementations for unimplemented primary operations
report `TransitDataSourceError.unsupported`; convenience adapters supply catalogs, language overloads, and one-shot
page wrappers where the narrower operation is implemented. Adjacent-page defaults likewise report the corresponding
unsupported paging capability rather than silently returning an empty result. A future provider can therefore
implement and advertise only the operations it actually supports. Every new `TransitDataSource` supplies its
descriptor explicitly, so
persisted source IDs never depend on a Swift type name. Consumers can inspect `descriptor.supports(_:)` before
presenting a capability.

Connection-search controls use a second, fine-grained contract. A descriptor lists its supported
`TransitConnectionOption` values in `connectionOptions`, covering Direct connections only, Via, detailed
means-of-transport, carrier, and line filters, transfer-count and transfer-time limits, walking limits, the two walking-transfer policies,
wheelchair-accessible and low-floor-only results, train preference, the three passenger-needs filters, busy-route
preference, bed/couchette preference, and trains without compulsory reservations independently. Advertising
`TransitDataSourceCapability.connections` does not imply support for any of these request options. Interfaces should
therefore use `connectionSearchOptions(for:language:)` to get the options and individual transport modes for the
selected timetable. IDOS reads them from its current connection form and checks each request against that form before
submitting the search. Providers with local knowledge can return the complete set synchronously from
`knownConnectionSearchOptions(for:)`. The default builds it from `supportsConnectionOption(_:for:)` and exposes all
transport modes when filtering is supported. For IDOS, `supportsConnectionOption(_:for:)` reports potential support.
Descriptors created without `connectionOptions`, including older decoded descriptors, declare none.

`stationTimetableDepartureResolution` is a separate capability from `stationTimetables` and `departures`. It means
that a consumer may pass a `TransitStationTimetableDepartureResolutionRequest` to
`resolveStationTimetableDeparture(request:language:)` and receive the provider's
`TransitStationTimetableDepartureResolution`. The request identifies the rendered value by indices and does not
interpret its text. Supporting both source surfaces does not imply that their identifiers, dates, display values,
or line and direction semantics can be matched. IDOS keeps its minute, weekday-label, and line matching inside
`IDOSDataSource`; another provider can use completely different display syntax when it implements and advertises
this capability.

`servicePermanentLinks` tells an interface that lazily loaded service details can supply a permanent provider URL.
Consumers can then present link sharing before fetching the complete service. Providers without the capability still
retain portable text sharing generated from their loaded service detail, without exposing an unavailable link action.

`TransitDataSourceRegistry` resolves providers by stable ID and exposes descriptors without coupling callers to
concrete implementations. Registration rejects duplicate provider IDs, case-insensitive duplicate timetable
identifiers within one provider, a default timetable absent from its catalog, a missing default provider, and any
default or catalog timetable whose `dataSourceID` differs from its
provider descriptor. Its ordinary `dataSources` determine source counts, default selection, and provider pickers;
the optional `explicitDataSources` remain resolvable by ID without participating in any of those implicit choices.
`descriptors` exposes only ordinary providers, while `explicitDataSourceDescriptors` exposes the second group. A
default source must always be ordinary, and provider IDs must remain unique across both groups.

`TransitDataSourceRegistry.builtIn` has `IDOSDataSource` as its sole ordinary provider and `.idos` as the default. It
also registers `MockTransitDataSource` under `.mock` as an explicit-only provider. The mock supplies stable,
network-free timetable, suggestion, coordinate-selection, connection, departure, station-timetable, departure
resolution, and service-detail fixtures for CLI tests and deliberate interface previews. It does not advertise
paging, permanent service links, exports, email, or connection-search options, so consumers exercise the same
capability filtering required for a partial live provider. Omitting a source therefore still selects IDOS while IDOS
is the only ordinary provider;
the mock is used only when a caller resolves `.mock` explicitly. `IDOSDataSource` implements all currently advertised
capabilities through publicly reachable IDOS endpoints.

Timetables are provider-owned values. `TransitTimetable.dataSourceID` identifies their source, while `identifier`
is the provider-neutral spelling of IDOS's historical `slug`. Older encoded timetables without a source ID decode
as IDOS values, and IDOS timetable JSON retains its existing representation.

Connection and departure paging is provider-owned too. `TransitConnectionPage` and `TransitDeparturePage` carry
their `dataSourceID` plus an opaque `TransitPageContinuation`. A caller passes the complete page back to the same
source with a `TransitPageDirection`; only that provider recovers and interprets its private continuation value.
Passing a page to another provider fails with `TransitDataSourceError.pageBelongsToDifferentSource`.

The main provider-neutral model types are:

- Requests and timetables: `TransitConnectionRequest`, `TransitDeparturesRequest`,
  `TransitStationTimetableRequest`, `TransitStationTimetableMunicipality`, `TransitPlaceSelection`,
  `TransitStationTimetableDepartureResolutionRequest`, `TransitDate`, `TransitTime`, `TransitTimetable`,
  `TransitTimetableValidity`, `TransitConnectionTransportModeFilter`, `TransitConnectionTransportModeFilterOperation`,
  `TransitConnectionTransportMode`, `TransitConnectionTransportModeGroup`, `TransitBedOrCouchettePreference`,
  `TransitLanguage`, and `TransitPageDirection`.
- Results: `TransitSuggestion`, `TransitConnection`, `TransitConnectionEmailDraft`, `TransitConnectionLeg`,
  `TransitDeparture`, `TransitServiceDetail`, `TransitServiceInformation`, `TransitServiceStop`,
  `TransitStationTimetable`, `TransitStationTimetableStop`, `TransitStationTimetableSchedule`,
  `TransitStationTimetableHour`, `TransitStationTimetableDepartureResolution`, `TransitServiceDateLimits`,
  `TransitConnectionPage`, `TransitDeparturePage`, and `TransitTransportMode`.
- Personal aliases: `StopAlias`, `StopAliasDatabase`, `StopAliasFile`, and `StopAliasError`.

`IDOSClient` remains a source-compatible type alias for `IDOSDataSource`. The earlier model names prefixed with
`IDOS`, such as `IDOSTimetable`, `IDOSConnectionRequest`, and `IDOSConnection`, are likewise aliases for their
canonical `Transit` names. Existing custom `IDOSClienting` implementations remain compatible through that
protocol's IDOS defaults. Its fallback descriptor advertises the operations that the original protocol required,
plus its timetable and coordinate adapters; historical optional defaults such as paging and exports stay hidden
until a conformer declares them explicitly. The legacy empty adjacent-page fallback remains available. New
integrations should use `TransitDataSource` or its capability protocols.

`IDOSDataSource.timetables` lists 118 current IDOS timetables, including ten integrated systems and 104 standalone
Urban Public Transport cities. Prague is represented by its `pid` catalog. `resolveTimetable(_:)` accepts each
built-in display name and URL slug, as well as custom IDOS slugs. The historical slug `vlakyautobusymhd` resolves to
All timetables. Requests for the retired `brandys` and `mnisekpodbrdy` catalogs report an invalid timetable.

Connection-result, service, and departure identifiers are opaque and must not be parsed by clients. Pass the exact
owning timetable back to `serviceDetail(id:timetable:language:)`; the shorter compatibility overload is suitable only
for historical IDOS identifiers that carry their own timetable context. Connection, departure, and suggestion values
retain a non-default IDOS timetable identifier when encoded, while values in the
historical default timetable keep their previous JSON representation. Older IDOS connection or suggestion JSON
without that field remains deliberately unscoped, so a caller can supply the original non-default timetable instead
of having compatibility decoding invent the global default as its owner. An explicitly non-IDOS value must include
both its source and timetable namespace when decoded. Models preserve the semantic information
received from IDOS, including line colors, transport modes, platforms,
tariff zones, carriers, delay details, and localized service notes when available. `TransitConnectionLeg` and
`TransitDeparture` expose the facilities and restrictions printed beside a result through their ordered
`serviceInformation` arrays. Each item keeps the complete IDOS tooltip text together with its classified category
and semantic symbol. Its computed `classificationRule` exposes the concrete ordered phrase, regular-expression, or
structural predicates that matched, while `.fallback` records that no specific text rule selected the retained
fallback meaning. Because the rule is recomputed from the source text rather than encoded, stored results remain
compatible; an absent service-information field in older encoded results decodes as an empty array. Encoded
connection-leg platform values retain IDOS's compact source notation, while `summaryLine` expands railway pairs such
as `2/3` to the unambiguous human-readable `platform 2 track 3`. When supplied by the provider,
`TransitConnection.departureDate` identifies the civil day of the first displayed departure and each
When IDOS shows a traffic restriction beside a connection leg's stops, that leg's `serviceInformation`
retains the localized warning with category `.trafficRestriction`.

`TransitConnectionLeg.departureDate` identifies the day of that particular service. This preserves different result
days and legs crossing midnight without requiring clients to parse opaque identifiers.
`TransitDeparture.serviceDate` likewise identifies the civil day of the time displayed on a station-board row, so
clients can transfer paged or overnight results without decoding the service identifier. Older encoded results
without these optional fields continue to decode them as `nil`.

The language-aware `findConnectionsPage(request:language:)` and
`findDeparturesPage(request:language:)` overloads request platform-supplied result text in English or Czech and
retain that language while loading adjacent pages. The overloads without a language keep their historical English
default, and custom `IDOSClienting` implementations remain compatible through the default protocol adapters.

For a provider conforming to `TransitConnectionFareProviding`, call
`connectionFares(for:timetable:language:)` with the selected connection and its owning timetable. The result keeps
sections and their tariff descriptions in itinerary order. IDOS loads these indicative basic fares from the
connection details behind its permanent link. An empty array indicates that no fare sections were published.
A provider conforming to `TransitConnectionDetailProviding` can return connection-wide remarks and fares in one
`connectionDetail(for:timetable:language:)` request. The remarks retain the provider's text and link labels in
the published order, including carrier contacts and any journey-wide notices. For a permanent IDOS link,
`TransitConnectionDetail.connection` contains the resolved itinerary when available, with its stops, times,
and legs.
Both `TransitConnectionDetail.trafficRestrictions` and `TransitServiceDetail.trafficRestrictions` retain
the published restriction descriptions with their links to further information.
A provider conforming to `TransitServiceFareProviding` can also return basic fares for the boarded segment of a
dated service. Call `serviceFares(for:stopRange:departureDate:language:)` with the indices in the loaded route
and the civil date at the boarding stop. IDOS prices the direct result for that exact run and pair of stops.

`TransitServiceDetail.stops` retains each published arrival time, departure time, and distance independently.
Stops that publish only a departure, as urban timetables often do, keep that time available in route displays and
when resolving a calendar or PDF export.
For service stops, IDOS labels such as `zóna` and `zone` identify the `tariffZone` field.
Kaštan preserves the published value (for example, `1-2`) and keeps transfer information in `notes`.
An empty zone has no value and adds no stop note.

`TransitServiceDetail.information` preserves every original IDOS information line as a writable compatibility view.
If IDOS lists replacement bus service in the route header alone, that notice is retained as well.
Its canonical `serviceInformation` storage adds a `TransitServiceInformation.Category` and the same semantic symbol
used by Kaštan's human-readable interfaces without replacing that text. Structured providers can supply exact
categories with `TransitServiceInformation(text:category:)` without imitating IDOS wording; encoded details retain
the raw field and add structured categories only
when text classification cannot recover that meaning. Categories distinguish passenger-facing meanings
such as replacement transport, accommodation, seating-class availability, onboard services, accessibility including
low-floor vehicles, tickets and reservations, operating calendars, restrictions, routes including skipped-stop
instructions, and carriers. Warning headings use `passengerWarning`, and instructions to book stops marked with
a phone symbol use `stopBooking`. Unrecognized text remains in the `general` category.

Tariff headings use `tariffMeasures` (🎫) and zone descriptions use `tariffZones` (🗺️).
`TransitServiceInformation.groups(in:)` groups a heading with all immediately following zone descriptions.
Each group preserves the original indices. Other notes and standalone zone descriptions form individual groups.

Create a `TransitPlaceSelection` from a chosen `TransitSuggestion` and pass it as `fromSelection`, `toSelection`,
`stationSelection`, or the corresponding element of `viaSelections` when the query must target that exact IDOS
object. The selection retains both the source and the timetable in which its opaque identifier is valid; IDOS
rejects a known timetable mismatch before interpreting that identifier. The historical IDOS initializer remains
usable as an unscoped compatibility value. This distinguishes, for example, a railway station from a municipality
with the same visible name.
`viaSelections` follows the order of `via`; use `nil` for any element that should retain free-text interpretation.
Leave endpoint or station selections unset for the same free-text interpretation as typing into the IDOS form
without choosing a suggestion.

Use `serviceDate` and `serviceTime` on search requests to pass a Gregorian civil date and local wall-clock time
without depending on any provider's wire format. A new data source reads these `TransitDate` and `TransitTime`
values directly and translates them only in its own transport adapter. The older `date` and `time` string fields
remain available for source compatibility with callers that already supply IDOS-formatted values; they are an
IDOS compatibility surface rather than an input format for new providers. When both representations are present,
`IDOSDataSource` gives the semantic value precedence.

Calendar-backed provider results make their civil zone explicit. Construct `TransitTimetableValidity` and
`TransitServiceDateLimits` with the `timeZone:` overload; `TransitServiceDateLimits.status(on:)` also accepts a
`TransitDate`, so consumers do not have to reinterpret the provider's day in the device time zone. The historical
two-argument IDOS date-limits initializer and older JSON without zone metadata retain Europe/Prague semantics.
IDOS JSON continues to omit that default identifier, while another provider's zone is encoded for a stable
round trip. `TransitDataSourceDescribing.serviceTimeZone` supplies the same zone to presentation that needs to
interpret provider text without an accompanying calendar model.

Connection requests expose the supported IDOS transport, transfer, and additional-parameter panels.
`transportModeFilter` is an optional `TransitConnectionTransportModeFilter` with one `operation` and a `modes` array.
The single operation makes `.only` and `.exclude` mutually exclusive: `.only` retains the union of every listed mode,
while `.exclude` removes every listed mode from the complete catalog. A `nil` filter retains the provider default. Its
stable mode cases follow four semantic groups:

- Trains: `.highestQualityTrain`, `.higherQualityTrain`, `.interregionalTrain`, and `.regionalTrain`.
- General: `.bus`, `.ship`, and `.other`.
- Buses: `.localBus`, `.longDistanceBus`, and `.internationalBus`.
- City transport includes `.cityTram`, `.cityBus`, `.cityCableway`, `.cityTrolleybus`, `.cityMetro`,
  `.cityRegionalBus`, `.cityAccessibleLine`, `.cityShip`, `.cityNightBus`, `.cityNightTram`,
  `.cityReplacementBus`, `.citySchoolBus`, `.cityContractBus`, `.cityRailReplacement`, `.cityTrain`,
  `.cityReplacementTram`, `.cityRegionalNightBus`, `.cityOther`, and `.cityDemandResponsive`.

`carrierFilter` and `lineFilter` each take an optional `TransitConnectionNameFilter` with one independent operation
(`.only` or `.exclude`) and a list of names. Use carrier names for `carrierFilter` and line numbers or names for
`lineFilter`. The initializer trims each entry and returns `nil` if the list has no nonblank entries. IDOS receives
the list in its comma-separated form when the selected timetable publishes the corresponding controls.

`maxTransfers` includes zero, while
`minimumTransferTime` accepts minute values or `-1` for the timetable's standard. `maximumTransferTime`,
`maximumWalkingTime`, and `maximumCityWalkingTime` use minutes. `walkToNearbyStops` controls whether the journey may
start or end at a stop reached on foot, and `sameNameWalkingTransfersOnly` restricts walking transfers to stops with
the same name. `wheelchairAccessibleConnectionsOnly` and `lowFloorConnectionsOnly` restrict result accessibility;
`preferTrainsOverBuses` and `preferBusyRoutes` select the corresponding routing strategies.
`trainConnectionsForWheelchairPassengers` and `trainConnectionsForPassengersWithChildren` apply the two train-only
passenger filters, while `connectionsForPassengersWithBicycles` applies to trains and buses.
`bedOrCouchettePreference` accepts `.noLimitation`, `.use`, or `.doNotUse` when the timetable offers accommodation.
`trainsWithoutCompulsoryReservationOnly` restricts train journeys to services without compulsory seat reservations.
Leave optional values as `nil` to retain the corresponding IDOS defaults. The accommodation preference's raw and
Codable values are the stable English strings
`noLimitation`, `use`, and `doNotUse`; the library translates them to IDOS's private numeric form values internally.

```swift
let trainTimetable = try dataSource.resolveTimetable("vlaky")
let searchOptions = try await dataSource.connectionSearchOptions(for: trainTimetable, language: .english)
if searchOptions.options.contains(.bedOrCouchettePreference) {
    let sleeperRequest = TransitConnectionRequest(
        timetable: trainTimetable,
        from: "Praha",
        to: "Košice",
        bedOrCouchettePreference: .use
    )
    let sleeperConnections = try await dataSource.findConnections(request: sleeperRequest)
}
```

For a connection endpoint obtained from a device's WGS-84 coordinates, first check the source's
`coordinatePlaceSelection` capability. Then call
`coordinatePlaceSelection(text:latitude:longitude:timetable:)` and pass the returned value together with its `text`
as `fromSelection` or `toSelection`. The caller supplies the localized visible text, such as `My location`; the
selected source owns the coordinate representation. The older `TransitPlaceSelection.currentLocation` convenience
remains available only as an IDOS compatibility surface.

`connectionCalendar` returns IDOS iCalendar text for a search result. `serviceCalendar` and `servicePDF`
resolve a dated service's permanent result link and return the corresponding native IDOS export. Calendar and PDF
exports accept an explicit language for their human-readable text; calendar calls without one retain the historical
English default for source compatibility. If IDOS supplies a dated-service link that no longer opens a connection
result, `IDOSDataSource` resolves the same provider-owned run from its date and complete route before requesting the
native export.
`timetableValidity` returns the inclusive first and last dates published by the selected IDOS timetable together
with its civil service-day zone.
`serviceDateLimits` returns the exact `runs`, `doesNotRun`, or `informationUnavailable` state that IDOS publishes
for every civil day in its native service date-restriction calendar. Its `referenceDate` anchors the first returned
month, while `firstDate`, `lastDate`, `firstServiceDate`, `lastServiceDate`, and both `status(on:)` overloads let a
client present only the interval actually supplied by IDOS instead of interpreting operating rules from prose. The
call throws `IDOSError.dateLimitsUnavailable` when
IDOS does not expose a usable native calendar for that service.

`connectionEmailDraft` loads IDOS's localized default message and the PDF and calendar attachment names for one
connection result. After an application has collected one or more recipient addresses and received explicit user
confirmation, `sendConnectionByEmail` asks IDOS to generate and deliver those attachments:

```swift
let draft = try await dataSource.connectionEmailDraft(
    for: connections[0],
    timetable: timetable,
    language: .czech
)

// Call only after the user confirms both the recipients and editable message.
try await dataSource.sendConnectionByEmail(
    connections[0],
    to: "passenger@example.com",
    message: draft.message,
    timetable: timetable,
    language: .czech
)
```

The recipient string may contain comma- or semicolon-separated addresses accepted by IDOS. The library sends that
string and the message directly to IDOS and does not persist either value. Email preparation requires the opaque
sharing data carried by a connection returned from an IDOS search; clients that construct or decode a connection
without that transient data receive `IDOSError.emailUnavailable`.

`searchStationTimetableLines` returns the terminal pair for every matching MHD line direction.
`searchStationTimetableStops` limits suggestions to one selected line, and `findStationTimetable` returns the
route, departures grouped by service day and hour, tariff zones, platforms or stands, keyed departure
`explanations`, general `notes`, lockout state, and matching IDOS URL. An explanation is separated only when its
key occurs beside a concrete departure. Platform or stand numbers are exposed on their corresponding
`TransitStationTimetableStop` instead of being duplicated in the timetable-wide notes. Human-readable text
received from IDOS uses the Unicode `→` symbol instead of an ASCII substitute; opaque identifiers and URLs
remain unchanged.

To open a concrete run from one rendered value, first check `stationTimetableDepartureResolution`, then call
`resolveStationTimetableDeparture(request:language:)`. The provider returns the exact `TransitDeparture`, the page
that contains it, the `TransitDeparturesRequest` suitable for handing to a station-board interface, and semantic
`TransitDate`/`TransitTime` values. Callers do not parse timetable hour labels or departure text themselves.

Eight integrated systems contain separate municipal Station Timetable catalogs. Use
`stationTimetableMunicipalities(for:)` on the selected data source to present the supported choices or
`resolveStationTimetableMunicipality(_:timetable:)` to accept either an IDOS municipality name or identifier. Pass
the same `TransitStationTimetableMunicipality` to the line and stop suggestion overloads and to
`TransitStationTimetableRequest`; the parsed `TransitStationTimetable` retains that choice.

| Timetable | Municipalities | Default |
| --- | --- | --- |
| ODIS | Bruntál, Český Těšín, Frýdek-Místek, Havířov, Karviná, Krnov, Nový Jičín, Opava, Orlová, Ostrava, Studénka, Třinec | Ostrava |
| IDOL | Česká Lípa, Jablonec nad Nisou, Liberec, Turnov | Česká Lípa |
| IDSOK | Hranice, Olomouc, Prostějov, Přerov, Šumperk, Zábřeh | Hranice |
| IREDO | Dvůr Králové nad Labem, Chrudim, Náchod, Přelouč, Rychnov nad Kněžnou, Týniště nad Orlicí, Vrchlabí | Dvůr Králové nad Labem |
| DÚK | Bílina, Děčín, Chomutov, Klášterec nad Ohří, Most-Litvínov, Roudnice nad Labem, Teplice, Ústí nad Labem, Varnsdorf | Ústí nad Labem |
| IDPK | Domažlice, Klatovy, Plzeň, Rokycany, Stříbro, Tachov | Plzeň |
| IDZK | Uherské Hradiště, Vsetín | Uherské Hradiště |
| IDESKA | České Budějovice, Český Krumlov, Jindřichův Hradec, Milevsko, Písek, Strakonice, Tábor, Vimperk | České Budějovice |

Timetables without a municipality chooser return an empty choice list and continue to use the
municipality-free overloads.

## Data Source

The built-in `IDOSDataSource` calls publicly reachable IDOS web endpoints and parses HTML and internal JSONP
responses. It is intended for low-frequency personal use, not as a stable or guaranteed data API.
