import Foundation
import Testing
@testable import Kastan

@Test func timetableResolverAcceptsKnownAliasesAndCustomSlugs() throws {
    #expect(try IDOSTimetable.resolve("all timetables").slug == "vlakyautobusymhdvse")
    #expect(try IDOSTimetable.resolve("vlakyautobusymhd") == .defaultTimetable)
    #expect(try IDOSTimetable.resolve("Trains + Buses + Urban Public Transport") == .defaultTimetable)
    #expect(try IDOSTimetable.resolve("Prague + PID").slug == "pid")
    #expect(try IDOSTimetable.resolve("IDSOK").slug == "idsok")
    #expect(try IDOSTimetable.resolve("IREDO").slug == "iredo")
    #expect(try IDOSTimetable.resolve("DÚK").slug == "duk")
    #expect(try IDOSTimetable.resolve("IDPK").slug == "idpk")
    #expect(try IDOSTimetable.resolve("IDZK").slug == "idzk")
    #expect(try IDOSTimetable.resolve("IDESKA").slug == "ideska")
    #expect(try IDOSTimetable.resolve("Frýdek-Místek").slug == "frydekmistek")
    #expect(try IDOSTimetable.resolve("Urban Public Transport Karlovy Vary").slug == "karlovyvary")
    #expect(try IDOSTimetable.resolve("Český Krumlov").slug == "ceskykrumlov")
    #expect(try IDOSTimetable.resolve("Dvůr Králové n. L.").slug == "dvurkralove")
    #expect(try IDOSTimetable.resolve("Jablonec nad Nisou").slug == "jablonec")
    #expect(try IDOSTimetable.resolve("Kralupy nad Vltavou").slug == "kralupy")
    #expect(try IDOSTimetable.resolve("Roudnice nad Labem").slug == "roudnice")
    #expect(try IDOSTimetable.resolve("Rychnov nad Kněžnou").slug == "rychnov")
    #expect(try IDOSTimetable.resolve("Zlín a Otrokovice").slug == "zlin")
    #expect(try IDOSTimetable.resolve("karlovyvary").slug == "karlovyvary")
}

@Test(arguments: ["brandys", "mnisekpodbrdy"])
func retiredCityTimetablesCannotSilentlySearchAllTimetables(slug: String) async {
    #expect(throws: IDOSError.self) {
        try IDOSTimetable.resolve(slug)
    }
    let source = IDOSDataSource(baseURL: URL(fileURLWithPath: "/unused"))
    let archived = IDOSTimetable(slug: slug, displayName: slug)
    do {
        _ = try await source.connectionSearchOptions(for: archived, language: .czech)
        Issue.record("Expected the retired timetable to be rejected before requesting its form.")
    } catch IDOSError.invalidTimetable(let value) {
        #expect(value == slug)
    } catch {
        Issue.record("Unexpected error: \(error).")
    }
}

@Test func timetableResolverRejectsUnknownNonSlugNames() throws {
    do {
        _ = try IDOSTimetable.resolve("MHD Karlovy Vary")
        Issue.record("Expected invalid timetable error.")
    } catch IDOSError.invalidTimetable(let value) {
        #expect(value == "MHD Karlovy Vary")
    } catch {
        Issue.record("Unexpected error: \(error).")
    }
}

@Test func directConnectionRequestUsesIDOSOnlyDirectParameter() {
    let directRequest = IDOSConnectionRequest(from: "Praha", to: "Brno", onlyDirect: true)
    let normalRequest = IDOSConnectionRequest(from: "Praha", to: "Brno")

    #expect(directRequest.formItems.contains(URLQueryItem(name: "OnlyDirect", value: "true")))
    #expect(!normalRequest.formItems.contains { $0.name == "OnlyDirect" })
}

@Test func connectionRequestUsesIDOSArrivalTimeParameter() {
    let arrivalRequest = IDOSConnectionRequest(from: "Praha", to: "Brno", isArrival: true)
    let departureRequest = IDOSConnectionRequest(from: "Praha", to: "Brno")

    #expect(arrivalRequest.formItems.contains(URLQueryItem(name: "IsArr", value: "True")))
    #expect(departureRequest.formItems.contains(URLQueryItem(name: "IsArr", value: "False")))
}

@Test func connectionRequestMatchesBrowserBasicSuccessfulControls() {
    let request = IDOSConnectionRequest(from: "Praha", to: "Brno")

    #expect(request.formItems == [
        URLQueryItem(name: "From", value: "Praha"),
        URLQueryItem(name: "FromHidden", value: "%0"),
        URLQueryItem(name: "PositionFromHidden", value: ""),
        URLQueryItem(name: "To", value: "Brno"),
        URLQueryItem(name: "ToHidden", value: "%0"),
        URLQueryItem(name: "PositionToHidden", value: ""),
        URLQueryItem(name: "AdvancedForm.Via[0]", value: ""),
        URLQueryItem(name: "AdvancedForm.ViaHidden[0]", value: ""),
        URLQueryItem(name: "AdvancedForm_ViaHiddenCoor_0_", value: ""),
        URLQueryItem(name: "Date", value: ""),
        URLQueryItem(name: "Time", value: ""),
        URLQueryItem(name: "IsArr", value: "False"),
        URLQueryItem(name: "DefaultMaxArcLengthFrom", value: "True"),
    ])
}

@Test func connectionRequestDistinguishesSelectedStationFromFreeText() throws {
    let suggestion = IDOSSuggestion(
        selectedText: "Frýdek-Místek",
        text: "Frýdek-Místek",
        description: "station, district Frýdek-Místek, trains",
        value: "100003",
        value2: "10357"
    )
    let selection = try #require(IDOSPlaceSelection(suggestion: suggestion))
    let destination = IDOSPlaceSelection(text: "Ostrava", listID: "1", itemID: "10278")
    let selectedRequest = IDOSConnectionRequest(
        from: "Frýdek-Místek",
        to: "Ostrava",
        fromSelection: selection,
        toSelection: destination
    )
    let freeTextRequest = IDOSConnectionRequest(from: "Frýdek-Místek", to: "Ostrava")

    #expect(selection.text == "Frýdek-Místek")
    #expect(selectedRequest.formItems.contains(URLQueryItem(
        name: "FromHidden",
        value: "Frýdek-Místek%100003%10357"
    )))
    #expect(selectedRequest.formItems.contains(URLQueryItem(
        name: "ToHidden",
        value: "Ostrava%1%10278"
    )))
    #expect(freeTextRequest.formItems.contains(URLQueryItem(name: "FromHidden", value: "%0")))
    #expect(freeTextRequest.formItems.contains(URLQueryItem(name: "ToHidden", value: "%0")))
}

@Test func connectionRequestCarriesCurrentWGS84Location() {
    let location = IDOSPlaceSelection.currentLocation(
        text: "My location",
        latitude: 49.1973914,
        longitude: 16.6191237
    )
    let request = IDOSConnectionRequest(
        from: location.text,
        to: "Brno",
        fromSelection: location
    )

    #expect(request.formItems.contains(URLQueryItem(
        name: "FromHidden",
        value: "loc: 49.197391; 16.619124%myPosition=true"
    )))
}

@Test func connectionRequestUsesIDOSMaximumTransfersParameter() {
    let limitedRequest = IDOSConnectionRequest(from: "Praha", to: "Brno", maxTransfers: 0)
    let normalRequest = IDOSConnectionRequest(from: "Praha", to: "Brno")

    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.AdvancedFormIsOpen", value: "true")))
    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MaxChange", value: "0")))
    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MinTime", value: "-1")))
    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MaxTime", value: "240")))
    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "trTypeId[154]", value: "154")))
    #expect(!normalRequest.formItems.contains { $0.name == "AdvancedForm.AdvancedFormIsOpen" })
    #expect(!normalRequest.formItems.contains { $0.name == "AdvancedForm.MaxChange" })
}

@Test func connectionRequestUsesIDOSMinimumTransferTimeParameter() {
    let limitedRequest = IDOSConnectionRequest(from: "Praha", to: "Brno", minimumTransferTime: 10)
    let normalRequest = IDOSConnectionRequest(from: "Praha", to: "Brno")

    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.AdvancedFormIsOpen", value: "true")))
    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MaxChange", value: "4")))
    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MinTime", value: "10")))
    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MaxTime", value: "240")))
    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MaxArcLength", value: "60")))
    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MaxArcLengthCity", value: "10")))
    #expect(limitedRequest.formItems.contains(URLQueryItem(name: "trTypeId[301]", value: "301")))
    #expect(!normalRequest.formItems.contains { $0.name == "AdvancedForm.AdvancedFormIsOpen" })
    #expect(!normalRequest.formItems.contains { $0.name == "AdvancedForm.MinTime" })
}

@Test func connectionRequestResolvesMutuallyExclusiveTransportModeFiltersToIDOSCheckboxes() {
    func transportTypeIDs(in request: IDOSConnectionRequest) -> [Int] {
        request.formItems.compactMap { item in
            guard item.name.hasPrefix("trTypeId[") else { return nil }
            return item.value.flatMap(Int.init)
        }
    }

    let onlyRequest = IDOSConnectionRequest(
        from: "Praha",
        to: "Brno",
        transportModeFilter: .init(
            operation: .only,
            modes: [.highestQualityTrain, .bus, .cityBus]
        )
    )
    let excludedRequest = IDOSConnectionRequest(
        from: "Praha",
        to: "Brno",
        transportModeFilter: .init(
            operation: .exclude,
            modes: [.regionalTrain]
        )
    )

    #expect(transportTypeIDs(in: onlyRequest) == [150, 154, 301])
    #expect(transportTypeIDs(in: excludedRequest) == [
        150, 151, 152, 154, 155, 156,
        200, 201, 202,
        300, 301, 302, 303, 304, 305, 306, 307, 308, 309, 310, 311, 312,
        314, 315, 317, 318, 319, 321,
    ])
    #expect(onlyRequest.formItems.contains(
        URLQueryItem(name: "AdvancedForm.AdvancedFormIsOpen", value: "true")
    ))
}

@Test func connectionRequestUsesTheCurrentlyPublishedBrowserFormContract() throws {
    let html = #"""
    <form id="connection-filter">
      <input name="AdvancedForm.AdvancedFormIsOpen" type="hidden" value="False">
      <input name="DefaultMaxArcLengthFrom" type="hidden" value="True">
      <input name="trTypeId[153]" type="checkbox" value="153" checked>
      <input name="trTypeId[999]" type="checkbox" value="999" checked>
      <select name="AdvancedForm.MaxChange">
        <option value="4">4</option><option selected="selected" value="7">7</option>
      </select>
      <select name="AdvancedForm.MinTime"><option selected value="20">20</option></select>
      <select name="AdvancedForm.MaxTime"><option selected value="360">360</option></select>
      <input name="AdvancedForm.LimitWalkArcs" type="checkbox" value="false">
      <input name="AdvancedForm.LowDeckConnTr" type="checkbox" value="false">
    </form>
    """#
    let contract = try #require(IDOSConnectionFormParser.contract(in: html))
    let request = IDOSConnectionRequest(
        from: "Praha",
        to: "Brno",
        transportModeFilter: .init(operation: .exclude, modes: [.regionalTrain]),
        sameNameWalkingTransfersOnly: true,
        lowFloorConnectionsOnly: false
    )
    let items = request.formItems(using: contract)

    #expect(contract.transportModeIDs == [153, 999])
    #expect(items.contains(URLQueryItem(name: "trTypeId[999]", value: "999")))
    #expect(!items.contains { $0.name == "trTypeId[153]" })
    #expect(items.contains(URLQueryItem(name: "AdvancedForm.AdvancedFormIsOpen", value: "true")))
    #expect(items.contains(URLQueryItem(name: "AdvancedForm.MaxChange", value: "7")))
    #expect(items.contains(URLQueryItem(name: "AdvancedForm.MinTime", value: "20")))
    #expect(items.contains(URLQueryItem(name: "AdvancedForm.MaxTime", value: "360")))
    #expect(items.contains(URLQueryItem(name: "AdvancedForm.LimitWalkArcs", value: "false")))
    #expect(!items.contains { $0.name == "AdvancedForm.LowDeckConnTr" })
    #expect(items.contains(URLQueryItem(name: "DefaultMaxArcLengthFrom", value: "True")))
}

@Test func connectionRequestUsesIDOSWalkingAndTransferParameters() {
    let customizedRequest = IDOSConnectionRequest(
        from: "Praha",
        to: "Brno",
        maximumTransferTime: 360,
        maximumWalkingTime: 45,
        maximumCityWalkingTime: 20,
        walkToNearbyStops: false,
        sameNameWalkingTransfersOnly: true
    )

    #expect(customizedRequest.formItems.contains(
        URLQueryItem(name: "AdvancedForm.AdvancedFormIsOpen", value: "true")
    ))
    #expect(customizedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MaxTime", value: "360")))
    #expect(customizedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MaxArcLength", value: "45")))
    #expect(customizedRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MaxArcLengthCity", value: "20")))
    #expect(!customizedRequest.formItems.contains { $0.name == "AdvancedForm.MaxArcLengthFrom" })
    #expect(customizedRequest.formItems.contains(
        URLQueryItem(name: "AdvancedForm.LimitWalkArcs", value: "false")
    ))
}

@Test func connectionRequestUsesIDOSAdditionalParameters() {
    let customizedRequest = IDOSConnectionRequest(
        from: "Praha",
        to: "Brno",
        wheelchairAccessibleConnectionsOnly: true,
        lowFloorConnectionsOnly: false,
        preferTrainsOverBuses: true,
        trainConnectionsForWheelchairPassengers: false,
        trainConnectionsForPassengersWithChildren: true,
        connectionsForPassengersWithBicycles: false,
        preferBusyRoutes: true
    )
    let normalRequest = IDOSConnectionRequest(from: "Praha", to: "Brno")

    #expect(customizedRequest.formItems.contains(
        URLQueryItem(name: "AdvancedForm.AdvancedFormIsOpen", value: "true")
    ))
    #expect(customizedRequest.formItems.contains(
        URLQueryItem(name: "AdvancedForm.LowDeckConn", value: "false")
    ))
    #expect(!customizedRequest.formItems.contains { $0.name == "AdvancedForm.LowDeckConnTr" })
    #expect(customizedRequest.formItems.contains(
        URLQueryItem(name: "AdvancedForm.PrefereTrains", value: "false")
    ))
    #expect(!customizedRequest.formItems.contains { $0.name == "AdvancedForm.WheelChair" })
    #expect(customizedRequest.formItems.contains(
        URLQueryItem(name: "AdvancedForm.Children", value: "false")
    ))
    #expect(!customizedRequest.formItems.contains { $0.name == "AdvancedForm.Bicycle" })
    #expect(customizedRequest.formItems.contains(
        URLQueryItem(name: "AdvancedForm.AutoStrategy", value: "false")
    ))
    #expect(!normalRequest.formItems.contains { item in
        [
            "AdvancedForm.LowDeckConn",
            "AdvancedForm.LowDeckConnTr",
            "AdvancedForm.PrefereTrains",
            "AdvancedForm.WheelChair",
            "AdvancedForm.Children",
            "AdvancedForm.Bicycle",
            "AdvancedForm.AutoStrategy",
        ].contains(item.name)
    })
}

@Test(arguments: TransitConnectionFilterOperation.allCases)
func connectionRequestSerializesCarrierAndLineFilters(operation: TransitConnectionFilterOperation) {
    let request = TransitConnectionRequest(
        from: "Praha",
        to: "Brno",
        carrierFilter: .init(operation: operation, names: [" České dráhy ", " ", "RegioJet"]),
        lineFilter: .init(operation: operation, names: ["R19", "Ex3"])
    )
    let items = request.formItems
    let radioValue = operation == .only ? "True" : "False"

    #expect(items.contains(.init(name: "AdvancedForm.AdvancedFormIsOpen", value: "true")))
    #expect(items.contains(.init(name: "AdvancedForm.OwnerMaskNames", value: "České dráhy,RegioJet")))
    #expect(items.contains(.init(name: "AdvancedForm.OwnerMaskExcludeInclude", value: radioValue)))
    #expect(items.contains(.init(name: "AdvancedForm.Num1MaskNames", value: "R19,Ex3")))
    #expect(items.contains(.init(name: "AdvancedForm.Num1MaskExcludeInclude", value: radioValue)))

    let unsupportedItems = request.formItems(using: .init(transportModeIDs: [], fieldValues: [:]))
    #expect(!unsupportedItems.contains { $0.name.contains("OwnerMask") || $0.name.contains("Num1Mask") })
    #expect(TransitConnectionNameFilter(operation: operation, names: ["  "]) == nil)
}

@Test(arguments: [
    (TransitConnectionTransportMode.cityMetro, 302),
    (TransitConnectionTransportMode.cityRegionalBus, 304),
    (TransitConnectionTransportMode.cityAccessibleLine, 305),
    (TransitConnectionTransportMode.cityShip, 307),
    (TransitConnectionTransportMode.cityNightBus, 308),
    (TransitConnectionTransportMode.cityNightTram, 309),
    (TransitConnectionTransportMode.cityReplacementBus, 310),
    (TransitConnectionTransportMode.citySchoolBus, 311),
    (TransitConnectionTransportMode.cityContractBus, 312),
    (TransitConnectionTransportMode.cityRailReplacement, 314),
    (TransitConnectionTransportMode.cityTrain, 315),
    (TransitConnectionTransportMode.cityReplacementTram, 317),
    (TransitConnectionTransportMode.cityRegionalNightBus, 318),
    (TransitConnectionTransportMode.cityOther, 319),
    (TransitConnectionTransportMode.cityDemandResponsive, 321),
])
func IDOSCanIncludeAndExcludeEachAdditionalCityMode(mode: TransitConnectionTransportMode, id: Int) throws {
    let available = IDOSConnectionFormContract.browserFallback.searchOptions
    #expect(available.transportModes.contains(mode))
    for operation in TransitConnectionFilterOperation.allCases {
        let request = TransitConnectionRequest(
            from: "Praha", to: "Brno", transportModeFilter: .init(operation: operation, modes: [mode])
        )
        try request.validate(using: available)
        let items = request.formItems.filter { $0.name.hasPrefix("trTypeId[") }
        let selected = items.contains(URLQueryItem(name: "trTypeId[\(id)]", value: String(id)))
        #expect(selected == (operation == .only))
        if operation == .only {
            #expect(items.count == 1)
        }
    }
}

@Test func IDOSDiscoversPublishedOptionsAndRejectsUnsupportedRequests() throws {
    let html = #"""
    <form id="connection-filter">
      <input name="AdvancedForm.AdvancedFormIsOpen" type="hidden" value="False">
      <input name="DefaultMaxArcLengthFrom" type="hidden" value="True">
      <input name="OnlyDirect" type="checkbox" value="true">
      <input name="AdvancedForm.Via[0]" type="text" value="">
      <input name="trTypeId[302]" type="checkbox" value="302">
      <input name="trTypeId[321]" type="checkbox" value="321">
      <input name="AdvancedForm.OwnerMaskNames" type="text" value="">
      <select name="AdvancedForm.MaxChange"><option value="4">4</option></select>
      <select name="AdvancedForm.MinTime"><option value="-1">Standard</option></select>
      <select name="AdvancedForm.MaxTime"><option value="240">240</option></select>
    </form>
    """#
    let contract = try #require(IDOSConnectionFormParser.contract(in: html))
    let options = contract.searchOptions
    #expect(options.options == [
        .onlyDirect, .via, .transportModeFilters, .maximumTransfers, .minimumTransferTime, .maximumTransferTime,
    ])
    #expect(options.transportModes == [.cityMetro, .cityDemandResponsive])

    let reservation = TransitConnectionRequest(
        from: "Praha", to: "Brno", trainsWithoutCompulsoryReservationOnly: true
    )
    #expect(throws: TransitDataSourceError.unsupportedConnectionOption(
        .trainsWithoutCompulsoryReservationOnly, timetable: reservation.timetable
    )) {
        try reservation.validate(using: options)
    }
    try reservation.validate(using: IDOSConnectionFormContract.browserFallback.searchOptions)
    #expect(reservation.formItems.contains(.init(name: "AdvancedForm.BigTrain", value: "true")))
    #expect(!reservation.formItems(using: contract).contains { $0.name == "AdvancedForm.BigTrain" })

    let mode = TransitConnectionRequest(
        from: "Praha", to: "Brno", transportModeFilter: .init(operation: .exclude, modes: [.cityNightBus])
    )
    #expect(throws: TransitDataSourceError.unsupportedConnectionTransportMode(.cityNightBus, timetable: mode.timetable)) {
        try mode.validate(using: options)
    }
}

@Test func connectionRequestUsesIDOSBedOrCouchettePreference() {
    let formValues: [TransitBedOrCouchettePreference: String] = [
        .noLimitation: "0",
        .use: "1",
        .doNotUse: "2",
    ]

    for preference in TransitBedOrCouchettePreference.allCases {
        let request = IDOSConnectionRequest(
            from: "Praha",
            to: "Brno",
            bedOrCouchettePreference: preference
        )

        #expect(request.formItems.contains(URLQueryItem(
            name: "AdvancedForm.UseBeds",
            value: formValues[preference]
        )))
        #expect(request.formItems.contains(URLQueryItem(
            name: "AdvancedForm.AdvancedFormIsOpen",
            value: "true"
        )))
    }

    let normalRequest = IDOSConnectionRequest(from: "Praha", to: "Brno")
    #expect(!normalRequest.formItems.contains { $0.name == "AdvancedForm.UseBeds" })
}

@Test func connectionRequestUsesIDOSViaParameters() throws {
    let selectedVia = try #require(IDOSPlaceSelection(suggestion: IDOSSuggestion(
        selectedText: "Pardubice hl.n.",
        text: "Pardubice hl.n.",
        description: "station, district Pardubice, trains",
        value: "100003",
        value2: "5456463"
    )))
    let viaRequest = IDOSConnectionRequest(
        from: "Praha",
        to: "Brno",
        via: ["Pardubice hl.n.", "Olomouc"],
        viaSelections: [selectedVia, nil]
    )
    let normalRequest = IDOSConnectionRequest(from: "Praha", to: "Brno")

    #expect(viaRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.AdvancedFormIsOpen", value: "true")))
    #expect(viaRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.Via[0]", value: "Pardubice hl.n.")))
    #expect(viaRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.Via[1]", value: "Olomouc")))
    #expect(viaRequest.formItems.contains(URLQueryItem(
        name: "AdvancedForm.ViaHidden[0]",
        value: "Pardubice hl.n.%100003%5456463"
    )))
    #expect(viaRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.ViaHidden[1]", value: "")))
    #expect(viaRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.MaxChange", value: "4")))
    #expect(viaRequest.formItems.contains(URLQueryItem(name: "trTypeId[301]", value: "301")))
    #expect(normalRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.Via[0]", value: "")))
    #expect(normalRequest.formItems.contains(URLQueryItem(name: "AdvancedForm.ViaHidden[0]", value: "")))
}

@Test func connectionRequestCarriesResultLimit() {
    let request = IDOSConnectionRequest(from: "Praha", to: "Brno", resultLimit: 12)

    #expect(request.resultLimit == 12)
    #expect(!request.formItems.contains { $0.name == "resultLimit" })
}

@Test func departuresRequestUsesIDOSParameters() {
    let selection = IDOSPlaceSelection(
        text: "Ostrava,Hrabůvka,Benzina",
        listID: "200003",
        itemID: "85812"
    )
    let request = IDOSDeparturesRequest(
        station: "Ostrava,Hrabůvka,Benzina",
        stationSelection: selection,
        date: "18.6.2026",
        time: "16:00",
        isArrival: true
    )

    #expect(request.formItems.contains(URLQueryItem(name: "From", value: "Ostrava,Hrabůvka,Benzina")))
    #expect(request.formItems.contains(URLQueryItem(
        name: "FromHidden",
        value: "Ostrava,Hrabůvka,Benzina%200003%85812"
    )))
    #expect(request.formItems.contains(URLQueryItem(name: "Date", value: "18.6.2026")))
    #expect(request.formItems.contains(URLQueryItem(name: "Time", value: "16:00")))
    #expect(request.formItems.contains(URLQueryItem(name: "IsArr", value: "True")))
    #expect(request.formItems.contains(URLQueryItem(name: "PositionFromHidden", value: "")))
    #expect(!request.formItems.contains { $0.name == "submit" })
}

@Test func stationTimetableRequestUsesIDOSParameters() {
    let request = IDOSStationTimetableRequest(
        timetable: IDOSTimetable(slug: "pid", displayName: "Prague + PID"),
        line: " Bus 154 ",
        from: " Strašnická ",
        to: " Sídliště Libuš ",
        date: "17.7.2026",
        wholeWeek: true
    )
    let values = Dictionary(uniqueKeysWithValues: request.queryItems.map { ($0.name, $0.value) })

    #expect(request.isComplete)
    #expect(values["date"] == "17.7.2026")
    #expect(values["l"] == "Bus 154")
    #expect(values["f"] == "Strašnická")
    #expect(values["t"] == "Sídliště Libuš")
    #expect(values["wholeweek"] == "true")
    #expect(values["submit"] == nil)
}

@Test func stationTimetableRequestUsesBrowserFormHiddenValues() throws {
    let html = #"""
    <form action="/en/odis/zjr/" id="connection-filter" method="post">
      <input name="TtIndex" type="hidden" value="3">
      <input name="TtName" type="hidden" value="FM">
      <input name="LineHidden" type="hidden" value="">
      <input name="FromHidden" type="hidden" value="%3">
      <input name="ToHidden" type="hidden" value="%3">
    </form>
    """#
    let contract = try #require(IDOSStationTimetableFormParser.contract(in: html))
    let request = IDOSStationTimetableRequest(
        timetable: IDOSTimetable(slug: "odis", displayName: "ODIS"),
        line: " Bus 301 ",
        from: " Řepiště,,U kříže ",
        to: " Místek,Riviéra ",
        serviceDate: TransitDate(year: 2026, month: 9, day: 7),
        wholeWeek: true
    )
    let values = Dictionary(uniqueKeysWithValues: request.formItems(using: contract).map {
        ($0.name, $0.value)
    })

    #expect(values["TtIndex"] == "3")
    #expect(values["TtName"] == "FM")
    #expect(values["Line"] == "Bus 301")
    #expect(values["LineHidden"] == "")
    #expect(values["From"] == "Řepiště,,U kříže")
    #expect(values["FromHidden"] == "%3")
    #expect(values["To"] == "Místek,Riviéra")
    #expect(values["ToHidden"] == "%3")
    #expect(values["Date"] == "7.9.2026")
    #expect(values["WholeWeek"] == "true")
}

@Test func odisStationTimetableMunicipalitiesMatchIDOSParameters() throws {
    let odis = try IDOSTimetable.resolve("odis")
    let municipalities = IDOSStationTimetableMunicipality.available(for: odis)
    let frydekMistek = try #require(
        try IDOSStationTimetableMunicipality.resolve("frydek-mistek", timetable: odis)
    )
    let request = IDOSStationTimetableRequest(
        timetable: odis,
        municipality: frydekMistek,
        line: "Bus 301",
        from: "Řepiště,,U kříže",
        to: "Místek,Riviéra"
    )
    let requestValues = Dictionary(uniqueKeysWithValues: request.queryItems.map { ($0.name, $0.value) })
    let suggestionValues = Dictionary(uniqueKeysWithValues: IDOSClient
        .stationTimetableSuggestionQueryItems(
            prefix: "301",
            limit: 8,
            municipality: frydekMistek,
            onlyStation: false
        )
        .map { ($0.name, $0.value) })

    #expect(municipalities.map(\.name) == [
        "Bruntál", "Český Těšín", "Frýdek-Místek", "Havířov", "Karviná", "Krnov",
        "Nový Jičín", "Opava", "Orlová", "Ostrava", "Studénka", "Třinec",
    ])
    #expect(frydekMistek.timetableIndex == 3)
    #expect(frydekMistek.timetableName == "FM")
    #expect(try IDOSStationTimetableMunicipality.resolve("FM", timetable: odis) == frydekMistek)
    #expect(IDOSStationTimetableMunicipality.default(for: odis)?.name == "Ostrava")
    #expect(IDOSStationTimetableMunicipality.available(
        for: IDOSTimetable(slug: "pid", displayName: "Prague + PID")
    ).isEmpty)
    #expect(requestValues["ttn"] == "FM")
    #expect(suggestionValues["bindTtIndex"] == "3")

    let defaultRequest = IDOSStationTimetableRequest(
        timetable: odis,
        line: "Tram 1",
        from: "Dubina",
        to: "Hlučínská"
    )
    let defaultValues = Dictionary(uniqueKeysWithValues: defaultRequest.queryItems.map { ($0.name, $0.value) })
    #expect(defaultValues["ttn"] == "ODIS")
}

@Test func iredoStationTimetableMunicipalitiesMatchIDOSParameters() throws {
    let iredo = try IDOSTimetable.resolve("iredo")
    let municipalities = IDOSStationTimetableMunicipality.available(for: iredo)
    let chrudim = try #require(
        try IDOSStationTimetableMunicipality.resolve("Chrudim", timetable: iredo)
    )
    let request = IDOSStationTimetableRequest(
        timetable: iredo,
        municipality: chrudim,
        line: "Bus 1",
        from: "Dopravní terminál",
        to: "Na Větrníku"
    )
    let requestValues = Dictionary(uniqueKeysWithValues: request.queryItems.map { ($0.name, $0.value) })
    let suggestionValues = Dictionary(uniqueKeysWithValues: IDOSClient
        .stationTimetableSuggestionQueryItems(
            prefix: "1",
            limit: 8,
            municipality: chrudim,
            onlyStation: false
        )
        .map { ($0.name, $0.value) })

    #expect(municipalities.map(\.name) == [
        "Dvůr Králové nad Labem", "Chrudim", "Náchod", "Přelouč",
        "Rychnov nad Kněžnou", "Týniště nad Orlicí", "Vrchlabí",
    ])
    #expect(chrudim.timetableIndex == 3)
    #expect(chrudim.timetableName == "Chrudim")
    #expect(
        try IDOSStationTimetableMunicipality.resolve("DvurKral", timetable: iredo)?.name
            == "Dvůr Králové nad Labem"
    )
    #expect(IDOSStationTimetableMunicipality.default(for: iredo)?.name == "Dvůr Králové nad Labem")
    #expect(requestValues["ttn"] == "Chrudim")
    #expect(suggestionValues["bindTtIndex"] == "3")

    let defaultRequest = IDOSStationTimetableRequest(
        timetable: iredo,
        line: "Bus 481",
        from: "Dvůr Králové n.L.,,nemocnice",
        to: "Dvůr Králové n.L.,,žel.st."
    )
    let defaultValues = Dictionary(
        uniqueKeysWithValues: defaultRequest.queryItems.map { ($0.name, $0.value) }
    )
    #expect(defaultValues["ttn"] == "DvurKral")
}

@Test func idolStationTimetableMunicipalitiesMatchIDOSParameters() throws {
    let idol = try IDOSTimetable.resolve("idol")
    let municipalities = IDOSStationTimetableMunicipality.available(for: idol)
    let liberec = try #require(
        try IDOSStationTimetableMunicipality.resolve("Liberec", timetable: idol)
    )
    let request = IDOSStationTimetableRequest(
        timetable: idol,
        municipality: liberec,
        line: "Tram 2",
        from: "Fügnerova",
        to: "Dolní Hanychov"
    )
    let requestValues = Dictionary(uniqueKeysWithValues: request.queryItems.map { ($0.name, $0.value) })
    let suggestionValues = Dictionary(uniqueKeysWithValues: IDOSClient
        .stationTimetableSuggestionQueryItems(
            prefix: "2",
            limit: 8,
            municipality: liberec,
            onlyStation: false
        )
        .map { ($0.name, $0.value) })

    #expect(municipalities.map(\.name) == [
        "Česká Lípa", "Jablonec nad Nisou", "Liberec", "Turnov",
    ])
    #expect(liberec.timetableIndex == 4)
    #expect(liberec.timetableName == "Liberec")
    #expect(
        try IDOSStationTimetableMunicipality.resolve("CeskaLipa", timetable: idol)?.name
            == "Česká Lípa"
    )
    #expect(IDOSStationTimetableMunicipality.default(for: idol)?.name == "Česká Lípa")
    #expect(requestValues["ttn"] == "Liberec")
    #expect(suggestionValues["bindTtIndex"] == "4")

    let defaultRequest = IDOSStationTimetableRequest(
        timetable: idol,
        line: "Bus 202",
        from: "Sídliště Lada",
        to: "Hlavní nádraží"
    )
    let defaultValues = Dictionary(
        uniqueKeysWithValues: defaultRequest.queryItems.map { ($0.name, $0.value) }
    )
    #expect(defaultValues["ttn"] == "CeskaLipa")
}

@Test func additionalIntegratedSystemMunicipalitiesMatchIDOSParameters() throws {
    let cases: [(
        slug: String,
        defaultIdentifier: String,
        municipalities: [IDOSStationTimetableMunicipality]
    )] = [
        (
            "idsok",
            "Hranice",
            [
                .init(name: "Hranice", timetableIndex: 2, timetableName: "Hranice"),
                .init(name: "Olomouc", timetableIndex: 3, timetableName: "Olomouc"),
                .init(name: "Prostějov", timetableIndex: 5, timetableName: "Prostej"),
                .init(name: "Přerov", timetableIndex: 4, timetableName: "Prerov"),
                .init(name: "Šumperk", timetableIndex: 6, timetableName: "Sumperk"),
                .init(name: "Zábřeh", timetableIndex: 7, timetableName: "Zabreh"),
            ]
        ),
        (
            "duk",
            "UL",
            [
                .init(name: "Bílina", timetableIndex: 8, timetableName: "Bilina"),
                .init(name: "Děčín", timetableIndex: 5, timetableName: "DC"),
                .init(name: "Chomutov", timetableIndex: 3, timetableName: "Chomutov"),
                .init(
                    name: "Klášterec nad Ohří",
                    timetableIndex: 9,
                    timetableName: "KlasterecNadOhri"
                ),
                .init(name: "Most-Litvínov", timetableIndex: 6, timetableName: "Most"),
                .init(
                    name: "Roudnice nad Labem",
                    timetableIndex: 7,
                    timetableName: "RoudniceNadLabem"
                ),
                .init(name: "Teplice", timetableIndex: 4, timetableName: "Teplice"),
                .init(name: "Ústí nad Labem", timetableIndex: 2, timetableName: "UL"),
                .init(name: "Varnsdorf", timetableIndex: 10, timetableName: "Varnsdorf"),
            ]
        ),
        (
            "idpk",
            "Plzen",
            [
                .init(name: "Domažlice", timetableIndex: 3, timetableName: "DO"),
                .init(name: "Klatovy", timetableIndex: 4, timetableName: "KT"),
                .init(name: "Plzeň", timetableIndex: 2, timetableName: "Plzen"),
                .init(name: "Rokycany", timetableIndex: 5, timetableName: "Rokycany"),
                .init(name: "Stříbro", timetableIndex: 6, timetableName: "Stribro"),
                .init(name: "Tachov", timetableIndex: 7, timetableName: "Tachov"),
            ]
        ),
        (
            "idzk",
            "UherskeHradiste",
            [
                .init(
                    name: "Uherské Hradiště",
                    timetableIndex: 2,
                    timetableName: "UherskeHradiste"
                ),
                .init(name: "Vsetín", timetableIndex: 3, timetableName: "Vsetin"),
            ]
        ),
        (
            "ideska",
            "CesBud",
            [
                .init(name: "České Budějovice", timetableIndex: 2, timetableName: "CesBud"),
                .init(name: "Český Krumlov", timetableIndex: 3, timetableName: "CeskyKrumlov"),
                .init(name: "Jindřichův Hradec", timetableIndex: 4, timetableName: "JinHrad"),
                .init(name: "Milevsko", timetableIndex: 5, timetableName: "Milevsko"),
                .init(name: "Písek", timetableIndex: 6, timetableName: "Pisek"),
                .init(name: "Strakonice", timetableIndex: 7, timetableName: "Strakon"),
                .init(name: "Tábor", timetableIndex: 8, timetableName: "Tabor"),
                .init(name: "Vimperk", timetableIndex: 9, timetableName: "Vimperk"),
            ]
        ),
    ]

    for item in cases {
        let timetable = try IDOSTimetable.resolve(item.slug)
        let municipalities = IDOSStationTimetableMunicipality.available(for: timetable)
        let expectedDefault = try #require(
            item.municipalities.first { $0.timetableName == item.defaultIdentifier }
        )
        let selected = try #require(item.municipalities.last)
        let request = IDOSStationTimetableRequest(
            timetable: timetable,
            municipality: selected,
            line: "Bus 1",
            from: "Start",
            to: "Destination"
        )
        let requestValues = Dictionary(
            uniqueKeysWithValues: request.queryItems.map { ($0.name, $0.value) }
        )
        let suggestionValues = Dictionary(uniqueKeysWithValues: IDOSClient
            .stationTimetableSuggestionQueryItems(
                prefix: "1",
                limit: 8,
                municipality: selected,
                onlyStation: false
            )
            .map { ($0.name, $0.value) })

        #expect(municipalities == item.municipalities)
        #expect(IDOSStationTimetableMunicipality.default(for: timetable) == expectedDefault)
        #expect(
            try IDOSStationTimetableMunicipality.resolve(
                selected.timetableName,
                timetable: timetable
            ) == selected
        )
        #expect(requestValues["ttn"] == selected.timetableName)
        #expect(suggestionValues["bindTtIndex"] == String(selected.timetableIndex))
    }
}

@Test func stationTimetableLineSuggestionKeepsDirectionTerminals() throws {
    let data = Data(
        #"[{"text":"Bus 154","description":"Strašnická-Sídliště Libuš","from":"Strašnická","to":"Sídliště Libuš"}]"#.utf8
    )
    let suggestions = try JSONDecoder().decode([IDOSSuggestion].self, from: data)

    #expect(suggestions.first?.text == "Bus 154")
    #expect(suggestions.first?.from == "Strašnická")
    #expect(suggestions.first?.to == "Sídliště Libuš")
}

@Test func presentationTextUsesUnicodeArrowsInHumanReadableIDOSValues() {
    let suggestion = IDOSSuggestion(
        selectedText: "Praha->Brno",
        text: "Praha -> Brno",
        description: "Praha hl.n. -> Brno hl.n.",
        region: "Praha -> Jihomoravský kraj",
        value: "opaque->identifier",
        from: "Praha->",
        to: "->Brno"
    )
    let normalized = IDOSPresentationText.normalize(suggestion)

    #expect(IDOSPresentationText.normalize("Praha -> Brno") == "Praha → Brno")
    #expect(normalized.selectedText == "Praha→Brno")
    #expect(normalized.text == "Praha → Brno")
    #expect(normalized.description == "Praha hl.n. → Brno hl.n.")
    #expect(normalized.region == "Praha → Jihomoravský kraj")
    #expect(normalized.from == "Praha→")
    #expect(normalized.to == "→Brno")
    #expect(normalized.value == "opaque->identifier")
}

@Test func jsonpParserDecodesCallbackPayload() throws {
    let data = Data(#"cb([{"text":"Praha"}]);"#.utf8)
    let payload = try IDOSJSONP.decodePayload(from: data)
    let suggestions = try JSONDecoder().decode([IDOSSuggestion].self, from: payload)

    #expect(suggestions == [IDOSSuggestion(
        selectedText: nil,
        text: "Praha",
        description: nil,
        region: nil,
        value: nil,
        value2: nil,
        iconId: nil,
        coorX: nil,
        coorY: nil
    )])
}

@Test func stationTimetableParserSeparatesRouteSchedulesExplanationsAndNotes() throws {
    let html = """
    <div class="connection-head relative zjr-panel">
      <h2 class="reset departures__title">
        <img src="/images/vyluka64.png" class="exception" title="Lockout timetable" />
        <span>Line Bus 154</span>
      </h2>
    </div>
    <div class="zjr-stations">
      <table class="zjr-table">
        <tbody>
          <tr>
            <td class="zjr-table__time right valign-top bold">0</td>
            <td class="zjr-table__station_name">
              <span class="bold">Strašnick&#225;</span>
              <span title="platform">(1)</span>
              <span title="request stop">(x)</span>
            </td>
            <td class="tarif">0</td>
          </tr>
          <tr>
            <td class="zjr-table__time right valign-top bold">1</td>
            <td class="zjr-table__station_name">
              <a class="fromStation" href="javascript:;" title="search from the station">Na Hroudě</a>
              <span title="stanoviště">(2)</span>
              <span title="wheelchair accessible stop">#</span>
            </td>
            <td class="tarif">B</td>
          </tr>
        </tbody>
      </table>
    </div>
    <div class="zjr-table-container zjrBorderBottom ">
      <table class="zjr-table times">
        <thead>
          <tr><th class="zjr-table__date right"></th><th>17.7.2026 Friday</th></tr>
        </thead>
        <tbody>
          <tr><td class="zjr-table__date right bold valign-top">5</td><td>13 35A <span>55</span></td></tr>
          <tr><td class="zjr-table__date right bold valign-top">6</td><td></td></tr>
        </tbody>
      </table>
    </div>
    <ul class="remarks-list">
      <li class="remarks-list__item"><img title="Line description" /> valid from 1.7.2026</li>
      <li class="remarks-list__item"><img title="Information note" /> 1: stanoviště</li>
      <li class="remarks-list__item"><img title="Information note" /> A: runs only to stop Háje</li>
      <li class="remarks-list__item"><img title="Information note" /> B: unused marker information</li>
      <li class="remarks-list__item"><img title="Information note" /> : Board through the front door</li>
    </ul>
    """
    let request = IDOSStationTimetableRequest(
        timetable: IDOSTimetable(slug: "pid", displayName: "Prague + PID"),
        line: "Bus 154",
        from: "Strašnická",
        to: "Sídliště Libuš"
    )
    let timetable = try #require(IDOSStationTimetableParser.parse(
        html: html,
        request: request,
        shareURL: "https://idos.cz/en/pid/zjr/?l=154"
    ))

    #expect(timetable.lineName == "Bus 154")
    #expect(timetable.transportMode == .bus)
    #expect(timetable.fromStop == "Strašnická")
    #expect(timetable.toStop == "Sídliště Libuš")
    #expect(timetable.isLockout)
    #expect(timetable.shareURL == "https://idos.cz/en/pid/zjr/?l=154")
    #expect(timetable.stops.map(\.name) == ["Strašnická", "Na Hroudě"])
    #expect(timetable.stops.map(\.minuteOffset) == [0, 1])
    #expect(timetable.stops.map(\.tariffZone) == ["0", "B"])
    #expect(timetable.stops.map(\.platform) == ["1", "2"])
    #expect(timetable.selectedStop?.name == "Strašnická")
    #expect(timetable.stops[0].notes == ["request stop"])
    #expect(timetable.stops[1].notes == ["wheelchair accessible stop"])
    #expect(timetable.schedules == [
        IDOSStationTimetableSchedule(
            label: "17.7.2026 Friday",
            hours: [
                IDOSStationTimetableHour(hour: "5", departures: ["13", "35A", "55"]),
                IDOSStationTimetableHour(hour: "6", departures: []),
            ]
        )
    ])
    #expect(timetable.explanations == ["A: runs only to stop Háje"])
    #expect(timetable.notes == [
        "valid from 1.7.2026",
        "B: unused marker information",
        "Board through the front door",
    ])
}

@Test func stationTimetableDecodesLegacyJSONWithoutExplanations() throws {
    let legacyJSON = """
    {
      "timetable": {"slug": "pid", "displayName": "Prague + PID"},
      "lineName": "Bus 154",
      "fromStop": "Strašnická",
      "toStop": "Sídliště Libuš",
      "stops": [],
      "schedules": [],
      "notes": ["valid from 1.7.2026"],
      "isLockout": false
    }
    """

    let timetable = try JSONDecoder().decode(
        IDOSStationTimetable.self,
        from: Data(legacyJSON.utf8)
    )

    #expect(timetable.explanations.isEmpty)
    #expect(timetable.notes == ["valid from 1.7.2026"])
}

@Test func connectionParserReadsBasicResultHtml() {
    let html = """
    <div id="connectionBox-396829589" class="box connection" data-share-url="https://idos.cz/detail">
      <p class="reset total">Overall time <strong>3 h 40 min</strong></p>
      <h3 title="fast train" style="color: #FF0000;"><span>R9 (R 981 Vysocina)</span></h3>
      <p class="specs">
        <span title="train also consists of 1st class coaches">1.2.</span>
        <span title="carriage with a wireless internet connection">Wi</span>
        <span title="carriage of registered luggage (until full capacity)">K</span>
        <span title="carriage suitable for transport of passengers using wheelchairs">NPP</span>
      </p>
      <p class="reset time  " title="">12:04</p><p class="station"><strong class="name ">Praha hl.n.</strong> <span><span title="tariff zone" class="color-lightgrey">P</span> <span title="platform" class="color-green">4</span></span></p>
      <p class="reset time  " title="">15:44</p><p class="station"><strong class="name ">Brno hl.n.</strong> <span><span title="tariff zone" class="color-lightgrey">100</span></span></p>
    </div>
    <script>
    var connResult = new Conn.ConnResult(params, null, {"connData":[{"connId":396829589,"trains":[{"ttIndex":0,"train":74552,"dateFromValue":"2026-06-18T00:00:00","timeFrom":"12:04"}]}]});
    </script>
    """

    let connections = IDOSConnectionParser.parse(
        html: html,
        timetable: IDOSTimetable(slug: "vlaky", displayName: "Trains")
    )

    #expect(connections.count == 1)
    #expect(connections.first?.id == "396829589")
    #expect(connections.first?.duration == "3 h 40 min")
    #expect(connections.first?.departureDate == TransitDate(year: 2026, month: 6, day: 18))
    #expect(connections.first?.legs.first?.name == "R9 (R 981 Vysocina)")
    #expect(connections.first?.legs.first?.id == "vlaky:0-74552-18.06.2026 12:04:00")
    #expect(connections.first?.legs.first?.departureDate == TransitDate(year: 2026, month: 6, day: 18))
    #expect(connections.first?.legs.first?.color == "#FF0000")
    #expect(connections.first?.legs.first?.transportMode == .train)
    #expect(connections.first?.legs.first?.fromTariffZone == "P")
    #expect(connections.first?.legs.first?.fromPlatform == "4")
    #expect(connections.first?.legs.first?.toTariffZone == "100")
    #expect(connections.first?.legs.first?.serviceInformation.map(\.category) == [
        .firstClassSeating,
        .wiFi,
        .bicycle,
        .wheelchair,
    ])
    #expect(connections.first?.legs.first?.serviceInformation.map(\.symbol) == [
        "1️⃣",
        "🛜",
        "🚲",
        "♿",
    ])
    #expect(connections.first?.summaryLine(number: 1).contains("🚆") == true)
    #expect(connections.first?.summaryLine(number: 1).contains("tariff zone P · platform 4") == true)
    #expect(connections.first?.summaryLine(number: 1).contains("\u{001B}[38;2;255;0;0mR9") == true)
}

@Test(arguments: ["Omezen&#237; provozu", "Traffic restrictions"])
func connectionParserKeepsTrafficRestrictionsOnTheirLeg(label: String) throws {
    let html = """
    <div id="connectionBox-1" class="box connection">
      <p class="reset total">Overall time <strong>1 h 32 min</strong></p>
      <div class="line-item">
        <h3 title="local train"><span>S2</span></h3>
        <p class="reset time">15:59</p><p class="station"><strong class="name">Bohumín</strong></p>
        <p class="reset time">16:20</p><p class="station"><strong class="name">Ostrava-Svinov</strong></p>
      </div>
      <div class="line-item">
        <h3 title="local train"><span>S4 (Os 3008)</span></h3>
        <p class="specs"><span title="alternate bus service">&#122;</span></p>
        <ul class="reset stations last">
          <li class="item active">
            <p class="reset time">17:08</p><p class="station"><strong class="name">Ostrava-Svinov</strong></p>
            <ul class="reset info info-warning">
              <li class="int-message">
                <a href="javascript: connResult.showDetail(1);" class="ico-warning">\(label)</a>
              </li>
            </ul>
          </li>
          <li class="item active last">
            <p class="reset time">17:31</p><p class="station"><strong class="name">Mošnov,Ostrava Airport</strong></p>
          </li>
        </ul>
      </div>
      <div class="connection-expand"></div>
    </div>
    """
    let connection = try #require(IDOSConnectionParser.parse(html: html).first)

    #expect(connection.legs.map(\.name) == ["S2", "S4 (Os 3008)"])
    #expect(connection.legs.map { $0.serviceInformation.map(\.category) } == [[], [.replacementBus, .trafficRestriction]])
    #expect(connection.legs.last?.serviceInformation.last?.text == label.replacingOccurrences(of: "&#237;", with: "í"))
}

@Test func connectionParserBuildsCalendarModelFromResultHtml() throws {
    let html = """
    <div id="connectionBox-396829589" class="box connection" data-share-url="https://idos.cz/en/vlaky/spojeni/prehled/?p=abc">
      <p class="reset total">Overall time <strong>3 h 40 min</strong></p>
      <h3 title="fast train"><span>R9 (R 981 Vysocina)</span></h3>
      <p class="reset time" title="">12:04</p><p class="station"><strong class="name ">Praha hl.n.</strong></p>
      <p class="reset time" title="">15:44</p><p class="station"><strong class="name ">Brno hl.n.</strong></p>
    </div>
    <script>
    var connResult = new Conn.ConnResult(params, null, {"handle":123,"connData":[{"connId":396829589,"trains":[]}],"searchItem":{"sCombName":"Trains"}});
    </script>
    """

    let connection = try #require(IDOSConnectionParser.parse(html: html).first)
    let model = try #require(connection.calendarModel)
    let data = try #require(model.data(using: .utf8))
    let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    let jsConnData = try #require(json["jsConnData"] as? [String: Any])
    let connData = try #require(jsConnData["connData"] as? [[String: Any]])

    #expect(jsConnData["handle"] as? Int == 123)
    #expect(jsConnData["permanentUrl"] as? String == "https://idos.cz/en/vlaky/spojeni/prehled/?p=abc")
    #expect(connData.first?["connId"] as? Int == 396829589)
    #expect(connData.first?["priceOffer"] is NSNull)

    let pdfModel = try #require(connection.pdfModel)
    let pdfData = try #require(pdfModel.data(using: .utf8))
    let pdfJSON = try #require(JSONSerialization.jsonObject(with: pdfData) as? [String: Any])
    let pdfConnectionData = try #require(pdfJSON["jsConnData"] as? [String: Any])

    #expect(pdfJSON["context"] as? Int == 2)
    #expect(pdfConnectionData["permanentUrl"] == nil)
}

@Test func connectionParserReadsCzechResultTextAndCombinedPlatform() throws {
    let html = """
    <div id="connectionBox-1" class="box connection">
      <p class="reset total">Celkový čas <strong>1 hod 46 min</strong></p>
      <h3 title="osobní vlak" style="color: #0000FF;"><span>S6 (Os 3133)</span></h3>
      <p class="specs">
        <span title="ve vlaku řazen vůz s bezdrátovým připojením k internetu">Wi</span>
      </p>
      <p class="reset time" title="">17:37</p><p class="station"><strong class="name">Valašské Meziříčí</strong> <span title="tarifní pásmo">240</span></p>
      <p class="reset time" title="">19:23</p><p class="station"><strong class="name">Ostrava hl.n.</strong> <span title="nástupiště/kolej">5/4</span></p>
    </div>
    """

    let connection = try #require(IDOSConnectionParser.parse(html: html).first)

    #expect(connection.duration == "1 hod 46 min")
    #expect(connection.legs.first?.fromTariffZone == "240")
    #expect(connection.legs.first?.toPlatform == "5/4")
    #expect(connection.summaryLine(number: 1).contains("platform 5 track 4"))
    #expect(connection.legs.first?.serviceInformation.map(\.category) == [.wiFi])
    #expect(
        connection.legs.first?.serviceInformation.map(\.text) == [
            "ve vlaku řazen vůz s bezdrátovým připojením k internetu",
        ]
    )
}

@Test func nestedFormEncodingMatchesIDOSSharingFields() throws {
    let model: [String: Any] = [
        "context": 2,
        "jsConnData": [
            "active": true,
            "connData": [["connId": 123, "priceOffer": NSNull()]],
            "searchItem": ["name": "Praha hl.n."],
        ],
    ]

    let data = try #require(IDOSFormEncoding.nestedData(rootName: "pdfModel", value: model))
    let value = try #require(String(data: data, encoding: .utf8))

    #expect(value == [
        "pdfModel%5Bcontext%5D=2",
        "pdfModel%5BjsConnData%5D%5Bactive%5D=true",
        "pdfModel%5BjsConnData%5D%5BconnData%5D%5B0%5D%5BconnId%5D=123",
        "pdfModel%5BjsConnData%5D%5BconnData%5D%5B0%5D%5BpriceOffer%5D=",
        "pdfModel%5BjsConnData%5D%5BsearchItem%5D%5Bname%5D=Praha+hl.n.",
    ].joined(separator: "&"))
}

@Test func connectionEmailDraftReadsIDOSMessageAndAttachmentNames() throws {
    let data = Data(
        #"{"filename":"connection.pdf","filename2":"connection.ics","message":"Prepared by IDOS","description":"Connection detail","error":null}"#.utf8
    )

    let draft = try IDOSClient.connectionEmailDraft(from: data)

    #expect(draft == IDOSConnectionEmailDraft(
        message: "Prepared by IDOS",
        description: "Connection detail",
        attachmentFileNames: ["connection.pdf", "connection.ics"]
    ))
}

@Test func connectionEmailDraftRejectsAnIDOSPreparationError() {
    let data = Data(
        #"{"filename":null,"filename2":null,"message":null,"description":null,"error":"Connection is unavailable."}"#.utf8
    )

    do {
        _ = try IDOSClient.connectionEmailDraft(from: data)
        Issue.record("Expected an unavailable email draft error.")
    } catch IDOSError.emailUnavailable {
        // The server's preparation error deliberately maps to the stable public capability error.
    } catch {
        Issue.record("Unexpected error: \(error).")
    }
}

@Test func connectionEmailDeliveryValidatesIDOSResultErrors() throws {
    try IDOSClient.validateConnectionEmailDelivery(
        from: Data(#"{"errors":[],"showErrorModal":false}"#.utf8)
    )

    do {
        try IDOSClient.validateConnectionEmailDelivery(
            from: Data(#"{"errors":["Invalid recipient.","Try again."],"showErrorModal":false}"#.utf8)
        )
        Issue.record("Expected an email delivery error.")
    } catch IDOSError.emailSendingFailed(let detail) {
        #expect(detail == "Invalid recipient. Try again.")
    } catch {
        Issue.record("Unexpected error: \(error).")
    }
}

@Test func connectionParserReadsPagingContextFromResultHtml() throws {
    let html = """
    <script>
    var connResult = new Conn.ConnResult(params, null, {
      "handle":123,
      "arrivalThere":"0001-01-01T00:00:00",
      "connData":[],
      "searchItem":{
        "oConn":{
          "oUserInput":{
            "dtSearchDate":"2026-06-21T12:00:00+02:00",
            "oFrom":{"sName":"Praha","sAdvancedName":"Praha"},
            "oTo":{"sName":"Brno","sAdvancedName":"Brno"}
          }
        }
      }
    });
    </script>
    """

    let context = try #require(IDOSConnectionParser.pagingContext(html: html))

    #expect(context.handle == 123)
    #expect(context.searchDate == "2026-06-21T12:00:00+02:00")
    #expect(context.arrivalThere == "0001-01-01T00:00:00")
    #expect(context.from == "Praha")
    #expect(context.to == "Brno")
    #expect(context.allowPrevious == true)
    #expect(context.allowNext == true)
}

@Test func connectionParserKeepsHtmlOutsideLineNames() {
    let html = """
    <div id="connectionBox-1122672429" class="box connection">
      <p class="reset total">Overall time <strong>38 min</strong></p>
      <h3 title="bus (Nove Dvory,Frydecka skladka >> Mistek,Riviera)" style="color: #0000FF;"><span>Bus 302</span></h3>
      <p class="reset time" title="">23:53</p><p class="station"><strong class="name ">Frýdek,Na Veselé</strong></p>
      <p class="reset time" title="">00:06</p><p class="station"><strong class="name ">Místek,Anenská</strong></p>
      <span class="operator"><span>Transdev Slezsko a.s.</span></span>
      <span class="delay-bubble">Currently no delay</span>
      <h3 title="local bus (Frenstat p.Radh.,,u skol >> Ostrava,Mor.Ostrava,Namesti Republiky)" style="color: #0000FF;"><span>Bus 980</span></h3>
      <p class="reset time" title="">00:13</p><p class="station"><strong class="name ">Frýdek-Místek,Místek,Anenská</strong></p>
      <p class="reset time" title="">00:31</p><p class="station"><strong class="name ">Ostrava,Hrabůvka,Benzina</strong></p>
    </div>
    <script>
    var connResult = new Conn.ConnResult(params, null, {"connData":[{"connId":1122672429,"trains":[
      {"ttIndex":0,"train":302,"dateFromValue":"2026-09-11T00:00:00","timeFrom":"23:53"},
      {"ttIndex":0,"train":980,"dateFromValue":"2026-09-12T00:00:00","timeFrom":"00:13"}
    ]}]});
    </script>
    """

    let connection = IDOSConnectionParser.parse(html: html).first
    let summary = connection?.summaryLine(number: 1)

    #expect(connection?.legs.map(\.name) == ["Bus 302", "Bus 980"])
    #expect(connection?.departureDate == TransitDate(year: 2026, month: 9, day: 11))
    #expect(connection?.legs.map(\.departureDate) == [
        TransitDate(year: 2026, month: 9, day: 11),
        TransitDate(year: 2026, month: 9, day: 12),
    ])
    #expect(connection?.legs.map(\.color) == ["#0000FF", "#0000FF"])
    #expect(connection?.legs.map(\.transportMode) == [.bus, .bus])
    #expect(connection?.legs.first?.carrier == "Transdev Slezsko a.s.")
    #expect(connection?.legs.first?.delay == "Currently no delay")
    #expect(summary?.contains("🚌") == true)
    #expect(summary?.contains("\u{001B}[38;2;0;0;255mBus 302") == true)
    #expect(summary?.contains("\n   🚌 \u{001B}[38;2;0;0;255mBus 980") == true)
    #expect(summary?.contains("; 🚌") == false)
    #expect(summary?.contains("style=") == false)
    #expect(summary?.contains("Transdev Slezsko a.s.") == true)
    #expect(summary?.contains("Currently no delay") == true)
}

@Test func connectionParserReadsMultipleHeadingsInsideSingleLineItem() {
    let html = """
    <div id="connectionBox-1" class="box connection">
      <p class="reset total">Overall time <strong>16 min</strong></p>
      <div class="line-item">
        <h3 title="bus (Řepiště,,U kříže >> Místek,Riviéra)" style="color: #0000FF;"><span>Bus 311</span></h3>
        <p class="reset time " title="" >10:10</p><p class="station"><strong class="name ">Frýdek,Sportovní hala Polárka</strong></p>
        <p class="reset time " title="" >10:13</p><p class="station"><strong class="name ">Místek,poliklinika</strong></p>
        <h3 title="bus (Místek,poliklinika >> Místek,poliklinika)" style="color: #0000FF;"><span>Bus 310</span></h3>
        <p class="reset time " title="" >10:15</p><p class="station"><strong class="name ">Místek,poliklinika</strong></p>
        <p class="reset time " title="" >10:26</p><p class="station"><strong class="name ">Frýdek,magistrát</strong></p>
      </div>
    </div>
    """

    let connection = IDOSConnectionParser.parse(html: html).first
    let summary = connection?.summaryLine(number: 1)

    #expect(connection?.legs.map(\.name) == ["Bus 311", "Bus 310"])
    #expect(connection?.legs.map(\.fromStation) == ["Frýdek,Sportovní hala Polárka", "Místek,poliklinika"])
    #expect(connection?.legs.map(\.toStation) == ["Místek,poliklinika", "Frýdek,magistrát"])
    #expect(summary?.contains("Bus 311") == true)
    #expect(summary?.contains("Bus 310") == true)
}

@Test func connectionParserInfersTrainFromRailLinePrefix() {
    let html = """
    <div id="connectionBox-401439022" class="box connection">
      <p class="reset total">Overall time <strong>2 h 39 min</strong></p>
      <h3 title="" style="color: #008000;"><span>RJ 1045 RegioJet</span></h3>
      <p class="reset time" title="">15:01</p><p class="station"><strong class="name ">Praha hl.n.</strong></p>
      <p class="reset time" title="">17:40</p><p class="station"><strong class="name ">Brno hl.n.</strong></p>
    </div>
    """

    let connection = IDOSConnectionParser.parse(html: html).first

    #expect(connection?.legs.first?.transportMode == .train)
    #expect(connection?.summaryLine(number: 1).contains("🚆") == true)
}

@Test func connectionParserKeepsMetropolitanTrainAsTrain() {
    let html = """
    <div id="connectionBox-1" class="box connection">
      <p class="reset total">Overall time <strong>2 h 37 min</strong></p>
      <h3 title="Eurocity (Praha hl.n. >> Budapest-Nyugati pu)"><span>Ex3 (EC 281 Metropolitan)</span></h3>
      <p class="reset time" title="">13:37</p><p class="station"><strong class="name ">Praha hl.n.</strong></p>
      <p class="reset time" title="">16:14</p><p class="station"><strong class="name ">Brno hl.n.</strong></p>
    </div>
    """

    let connection = IDOSConnectionParser.parse(html: html).first

    #expect(connection?.legs.first?.transportMode == .train)
    #expect(connection?.summaryLine(number: 1).contains("🚆") == true)
}

@Test func departureParserReadsDeparturesTableRows() throws {
    let html = """
    <h2 class="depTitlePage">Departures from Fr&#253;dek,Sportovn&#237; hala Pol&#225;rka</h2>
    <tr class="dep-row dep-row-first" data-ttindex="1" data-train="4286" data-datetime="18.06.2026 16:03:00" data-stationname="Rožnov p.Radh.,,aut.st.">
      <td class="departures-table__cell departures-table__cell--height-collapse" title="Arrival station"><h3>Rožnov p.Radh.,,aut.st.</h3></td>
      <td class="departures-table__cell departures-table__cell--height-collapse">
        <span class="wwwtt tt-icon-dep" style="color:#0000FF">&#247;</span>
        <span class="desc"><span class="code"><h3 style="color:#0000FF; display:inline">Bus 980</h3>
          <span title="train also consists of 1st class coaches">1.2.</span>
          <span title="carriage with a wireless internet connection">Wi</span>
          <span title="carriage of registered luggage (until full capacity)">K</span>
          <span title="coach suitable for carriage of people on wheelchairs">NP</span>
        </span></span>
      </td>
      <td class="departures-table__cell"><h3>16:03</h3></td>
      <td class="departures-table__cell"><span title="tariff zone" class="color-lightgrey">70</span> <span title="platform" class="color-lightgrey">1</span></td>
    </tr>
    <tr class="dep-row dep-row-second" data-ttindex="1" data-train="4286" data-datetime="18.06.2026 16:03:00">
      <td class="departures-table__cell small"><span title="pass via" class="color-lightgrey">via Frýdek-Místek,Místek,Anenská</span></td>
      <td class="departures-table__cell small"><span title="dopravce" class="color-lightgrey">Transdev Slezsko a.s.</span></td>
      <td class="departures-table__cell cell-delay" colspan="2"><a href="javascript:;" class="delay-bubble">Currently no delay</a></td>
    </tr>
    """

    let departure = IDOSDepartureParser.parse(
        html: html,
        timetable: IDOSTimetable(slug: "odis", displayName: "ODIS")
    ).first

    #expect(departure?.id == "odis:1-4286-18.06.2026 16:03:00")
    #expect(departure?.serviceDate == TransitDate(year: 2026, month: 6, day: 18))
    #expect(departure?.stationName == "Frýdek,Sportovní hala Polárka")
    #expect(departure?.time == "16:03")
    #expect(departure?.lineName == "Bus 980")
    #expect(departure?.lineColor == "#0000FF")
    #expect(departure?.transportMode == .bus)
    #expect(departure?.destination == "Rožnov p.Radh.,,aut.st.")
    #expect(departure?.tariffZone == "70")
    #expect(departure?.platform == "1")
    #expect(departure?.via == "Frýdek-Místek,Místek,Anenská")
    #expect(departure?.carrier == "Transdev Slezsko a.s.")
    #expect(departure?.delay == "Currently no delay")
    #expect(departure?.serviceInformation.map(\.text) == [
        "train also consists of 1st class coaches",
        "carriage with a wireless internet connection",
        "carriage of registered luggage (until full capacity)",
        "coach suitable for carriage of people on wheelchairs",
    ])
    #expect(departure?.serviceInformation.map(\.category) == [
        .firstClassSeating,
        .wiFi,
        .bicycle,
        .wheelchair,
    ])
    #expect(departure?.summaryLine(number: 1).contains("🚌") == true)
    #expect(departure?.summaryLine(number: 1).contains("tariff zone 70 · platform 1") == true)
    let scheduledDate = try #require(departure.flatMap { IDOSDepartureParser.scheduledDate(for: $0) })
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Prague")!
    let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: scheduledDate)
    #expect(components.year == 2026)
    #expect(components.month == 6)
    #expect(components.day == 18)
    #expect(components.hour == 16)
    #expect(components.minute == 3)
}

@Test func departureParserReadsCzechStationBoardText() throws {
    let html = """
    <h2 class="depTitlePage">Odjezdy z Ostrava-Kunčičky</h2>
    <tr class="dep-row dep-row-first" data-ttindex="0" data-train="173271" data-datetime="04.08.2026 18:24:00" data-stationname="Ostrava hl.n.">
      <td><h3>Ostrava hl.n.</h3></td>
      <td><span class="desc"><span class="code"><h3 style="color:#0000FF">S6 (Os 3133)</h3>
        <span title="přeprava spoluzavazadel (do vyčerpání kapacity)">K</span>
      </span></span></td>
      <td><h3>18:24</h3></td>
      <td><span title="kolej">2</span></td>
    </tr>
    <tr class="dep-row dep-row-second">
      <td><span title="projíždí přes">přes Ostrava střed, Ostrava-Stodolní</span></td>
      <td><span title="dopravce">České dráhy, a.s.</span></td>
    </tr>
    """

    let departure = try #require(IDOSDepartureParser.parse(html: html).first)

    #expect(departure.stationName == "Ostrava-Kunčičky")
    #expect(departure.platform == "2")
    #expect(departure.via == "Ostrava střed, Ostrava-Stodolní")
    #expect(departure.serviceInformation.map(\.category) == [.bicycle])
}

@Test func departureParserPadsSingleDigitHourForServiceDetailID() throws {
    let html = """
    <tr class="dep-row dep-row-first" data-ttindex="0" data-train="281" data-datetime="31.08.2026 9:53:00" data-stationname="Frýdek-Místek,Místek,Ostravská">
      <td><h3>Frýdek-Místek,Místek,Ostravská</h3></td>
      <td><h3>Bus 302</h3></td>
      <td><h3>9:53</h3></td>
    </tr>
    <tr class="dep-row dep-row-second"><td></td></tr>
    """
    let timetable = IDOSTimetable(slug: "frydekmistek", displayName: "Urban Public Transport Frýdek-Místek")

    let departure = try #require(IDOSDepartureParser.parse(html: html, timetable: timetable).first)
    let reference = try IDOSServiceReference(id: departure.id, fallbackTimetable: .defaultTimetable)

    #expect(departure.id == "frydekmistek:0-281-31.08.2026 09:53:00")
    #expect(reference.id == departure.id)
    #expect(reference.hour == 9)
    #expect(IDOSDepartureParser.scheduledDate(for: departure) != nil)
}

@Test func serviceDetailParserReadsCompleteRouteAndInformation() throws {
    let html = """
    <div id="train-detail-151" data-share-url="https://idos.cz/service">
      <p class="line-top-date print-only">Departure from the initial station <strong>18.6.2026</strong></p>
      <h1 title="fast train" style="color: #008000;"><span>RJ 1051 RegioJet</span></h1>
      <ul class="reset line-itinerary">
        <li class="item inactive" title="Traffic restrictions">
          <span class="arrival"><span class="label out"></span></span>
          <span class="departure"><span class="label out"></span>11:45</span>
          <strong class="name">Praha-Zahradn&#237; Město</strong>
          <span class="fixed-codes"><span title="track">3</span></span>
          <span class="distance"><span class="label out"></span>0 km</span>
        </li>
        <li class="item" title="Click to refresh the current service position.">
          <span class="arrival"><span class="label out"></span>11:53</span>
          <span class="departure"><span class="label out"></span>12:04</span>
          <strong class="name">Praha hl.n.</strong>
          <span title="transfer to the undeground">#</span>
          <button title="Click to update the vehicle position."></button>
          <span class="fixed-codes"><span title="tariff zone">P</span></span>
          <span class="distance"><span class="label out"></span>7 km</span>
        </li>
        <li class="item" title="">
          <span class="arrival"><span class="label out"></span>15:44</span>
          <span class="departure"><span class="label out"></span></span>
          <strong class="name">Brno hl.n.</strong>
          <span class="fixed-codes"><span title="platform/track">3/1</span></span>
          <span class="distance"><span class="label out"></span>262 km</span>
        </li>
      </ul>
      <ul class="reset messages">
        <li class="message-red"><h3>Important information</h3><ul>
          <li>There is a planned traffic restriction.</li>
          <li class="remarks-list__item">České dráhy, a.s.</li>
        </ul></li>
      </ul>
      <ul class="reset line-share"></ul>
    </div>
    """

    let detail = try #require(IDOSServiceDetailParser.parse(
        html: html,
        id: "vlaky:0-74552-18.06.2026 12:04:00",
        timetable: IDOSTimetable(slug: "vlaky", displayName: "Trains")
    ))

    #expect(detail.name == "RJ 1051 RegioJet")
    #expect(detail.timetable.slug == "vlaky")
    #expect(detail.color == "#008000")
    #expect(detail.transportMode == .train)
    #expect(detail.date == "18.6.2026")
    #expect(detail.stops.count == 3)
    #expect(detail.stops[0].name == "Praha-Zahradní Město")
    #expect(detail.stops[0].track == "3")
    #expect(detail.stops[0].notes == ["Traffic restrictions"])
    #expect(detail.stops[1].arrivalTime == "11:53")
    #expect(detail.stops[1].departureTime == "12:04")
    #expect(detail.stops[1].tariffZone == "P")
    #expect(detail.stops[1].notes == ["transfer to the undeground"])
    #expect(detail.stops[2].platformTrack == "3/1")
    #expect(detail.stops[2].notes.isEmpty)
    #expect(detail.information == ["There is a planned traffic restriction.", "České dráhy, a.s."])
    #expect(detail.shareURL == "https://idos.cz/service")
}

/// Retains the complete dated route and its export lookup when IDOS adds stop-layout classes.
@Test func serviceDetailKeepsStopValuesWithPresentationClasses() throws {
    let html = """
    <div data-share-url="https://idos.cz/service">
      <h1 title="bus"><span>Bus 314</span></h1>
      <p class="line-top-date"><strong>14.11.2026</strong></p>
      <ul class="reset line-itinerary">
        <li class="item inactive">
          <span class="arrival"><span class="label out"></span></span>
          <span class="departure-note"><span class="label out"></span>9:00</span>
          <span class="departure empty-arr-time"><span class="label out"></span>10:00</span>
          <strong class="name">Frýdek,žel.st.</strong>
          <span class="distance"><span class="label out"></span>0 km</span>
        </li>
        <li class="item">
          <span class="highlighted arrival"><span class="label out"></span>10:01</span>
          <span class="empty-arr-time departure"><span class="label out"></span>10:02</span>
          <strong class="name">Frýdek,Na Veselé</strong>
          <span class="highlighted distance"><span class="label out"></span>1 km</span>
        </li>
        <li class="item">
          <span class="arrival empty-dep-time"><span class="label out"></span>10:27</span>
          <span class="departure"><span class="label out"></span></span>
          <strong class="name">Janovice,,konečná</strong>
          <span class="distance highlighted"><span class="label out"></span>16 km</span>
        </li>
      </ul>
    </div>
    """
    let timetable = try TransitTimetable.resolve("frydekmistek")
    let detail = try #require(IDOSServiceDetailParser.parse(
        html: html,
        id: "frydekmistek:0-1923-14.11.2026 10:02:00",
        timetable: timetable
    ))

    #expect(detail.stops.map(\.arrivalTime) == [nil, "10:01", "10:27"])
    #expect(detail.stops.map(\.departureTime) == ["10:00", "10:02", nil])
    #expect(detail.stops.map(\.distance) == ["0 km", "1 km", "16 km"])

    let search = try #require(IDOSServiceExportConnectionSearch(service: detail))
    #expect(search.request.from == "Frýdek,žel.st.")
    #expect(search.request.to == "Janovice,,konečná")
    #expect(search.request.date == "14.11.2026")
    #expect(search.request.time == "10:00")
}

@Test(arguments: [true, false])
func serviceDetailReadsReplacementBusFromItsHeaderWhenAFullRemarkIsMissing(hasRemark: Bool) throws {
    let remark = "Náhradní autobusová doprava (Studénka > Mošnov,Ostrava Airport)"
    let remarks = hasRemark ? """
    <ul class="reset messages">
      <li class="remarks-list__item">\(remark)</li>
    </ul>
    <ul class="reset line-share"></ul>
    """ : ""
    let html = """
    <h1 title="local train"><span>S4 (Os 3008)</span></h1>
    <p class="specs">
      <span class="fixed-codes-red"><span class="wwwtt fcext" title="alternate bus service">&#122;</span></span>
      <span title="carriage with a wireless internet connection">&#186;</span>
    </p>
    <ul class="reset line-itinerary">
      <li class="item inactive" title="Replacement bus service"><strong class="name">Studénka</strong></li>
      <li class="item inactive" title="Replacement bus service"><strong class="name">Mošnov,Ostrava Airport</strong></li>
    </ul>
    \(remarks)
    """
    let detail = try #require(IDOSServiceDetailParser.parse(
        html: html,
        id: "vlaky:0-73230-30.11.2026 16:19:00",
        language: .english
    ))

    #expect(detail.transportMode == .train)
    #expect(detail.serviceInformation.map(\.category) == [.replacementBus])
    #expect(detail.information == [hasRemark ? remark : "alternate bus service"])
    #expect(detail.stops.map(\.notes) == [["Replacement bus service"], ["Replacement bus service"]])
}

@Test func serviceDetailKeepsOnlyTheRequestedVariantOfBilingualCarrierInformation() throws {
    let html = """
    <div id="train-detail-151">
      <h1 title="bus"><span>RJ 1030 RegioJet</span></h1>
      <ul class="reset line-itinerary">
        <li class="item" title="">
          <span class="departure"><span class="label out"></span>10:00</span>
          <strong class="name">Brno</strong>
        </li>
        <li class="item" title="">
          <span class="arrival"><span class="label out"></span>12:30</span>
          <strong class="name">Praha</strong>
        </li>
      </ul>
      <ul class="reset messages"><li class="message"><h3>Information</h3><ul>
        <li>Brno-Praha</li>
        <li>RegioJet/STUDENT AGENCY k.s.; Brno; 222 222 221</li>
        <li>All information on www.regiojet.com</li>
        <li>Na lince je povinná rezervace místa. Na lince platí jízdné v tarifu dopravce. Informace o tarifu jsou uveřejněny v autobusech.</li>
        <li>Veškeré informace dostupné na www.regiojet.cz</li>
        <li>Places reservation required on the line. There is a valid tariff set by the carrier. The information about the tariff are published in busses.</li>
      </ul></li></ul>
      <ul class="reset line-share"></ul>
    </div>
    """

    let czech = try #require(IDOSServiceDetailParser.parse(
        html: html,
        id: "autobusy:1-1030-20.07.2026 10:00:00",
        language: .czech
    ))
    let english = try #require(IDOSServiceDetailParser.parse(
        html: html,
        id: "autobusy:1-1030-20.07.2026 10:00:00",
        language: .english
    ))

    #expect(czech.information == [
        "Brno-Praha",
        "RegioJet/STUDENT AGENCY k.s.; Brno; 222 222 221",
        "Na lince je povinná rezervace místa. Na lince platí jízdné v tarifu dopravce. Informace o tarifu jsou uveřejněny v autobusech.",
        "Veškeré informace dostupné na www.regiojet.cz",
    ])
    #expect(english.information == [
        "Brno-Praha",
        "RegioJet/STUDENT AGENCY k.s.; Brno; 222 222 221",
        "All information on www.regiojet.com",
        "Places reservation required on the line. There is a valid tariff set by the carrier. The information about the tariff are published in busses.",
    ])
}

@Test func serviceReferenceUsesEmbeddedTimetableAndCanonicalizesLegacyIDs() throws {
    let fallback = IDOSTimetable(slug: "odis", displayName: "ODIS")
    let selfContained = try IDOSServiceReference(
        id: "vlaky:0-74552-18.06.2026 12:04:00",
        fallbackTimetable: fallback
    )
    let legacy = try IDOSServiceReference(
        id: "1-4286-18.06.2026 16:03:00",
        fallbackTimetable: fallback
    )

    #expect(selfContained.timetable.slug == "vlaky")
    #expect(selfContained.id == "vlaky:0-74552-18.06.2026 12:04:00")
    #expect(legacy.timetable.slug == "odis")
    #expect(legacy.id == "odis:1-4286-18.06.2026 16:03:00")
}

/// Rebuilds a failed urban-service export from the complete dated route and the provider-owned run ID.
@Test func serviceExportSearchFindsTheSameRunFromItsInitialStop() throws {
    let timetable = IDOSTimetable(
        slug: "frydekmistek",
        displayName: "Urban Public Transport Frýdek-Místek"
    )
    let service = TransitServiceDetail(
        id: "frydekmistek:0-271-11.09.2026 07:42:00",
        timetable: timetable,
        name: "Bus 302",
        date: "11.9.2026",
        stops: [
            TransitServiceStop(name: "Nové Dvory,Frýdecká skládka", departureTime: "7:31"),
            TransitServiceStop(name: "Frýdek,Na Veselé", departureTime: "7:42"),
            TransitServiceStop(name: "Místek,Riviéra", arrivalTime: "8:00"),
        ]
    )
    let search = try #require(IDOSServiceExportConnectionSearch(service: service))

    #expect(search.request.timetable == timetable)
    #expect(search.request.from == "Nové Dvory,Frýdecká skládka")
    #expect(search.request.to == "Místek,Riviéra")
    #expect(search.request.date == "11.9.2026")
    #expect(search.request.time == "7:31")
    #expect(search.request.onlyDirect)

    func connection(id: String, serviceID: String) -> TransitConnection {
        TransitConnection(
            timetableIdentifier: timetable.identifier,
            id: id,
            departureTime: "7:31",
            departureStation: "Nové Dvory,Frýdecká skládka",
            arrivalTime: "8:00",
            arrivalStation: "Místek,Riviéra",
            duration: "29 min",
            legs: [
                TransitConnectionLeg(
                    name: "Bus 302",
                    id: serviceID,
                    departureTime: "7:31",
                    fromStation: "Nové Dvory,Frýdecká skládka",
                    arrivalTime: "8:00",
                    toStation: "Místek,Riviéra"
                ),
            ]
        )
    }

    let otherRun = connection(
        id: "1",
        serviceID: "frydekmistek:0-275-11.09.2026 08:12:00"
    )
    let sameServiceOnAnotherDay = connection(
        id: "3",
        serviceID: "frydekmistek:0-271-12.09.2026 07:31:00"
    )
    let sameRunAtItsInitialStop = connection(
        id: "2",
        serviceID: "frydekmistek:0-271-11.09.2026 07:31:00"
    )

    #expect(search.matchingConnection(
        in: [otherRun, sameServiceOnAnotherDay, sameRunAtItsInitialStop]
    )?.id == "2")
}

@Test func idosLanguageBuildsLocalizedEndpointPaths() {
    let timetable = IDOSTimetable(slug: "vlaky", displayName: "Trains")

    #expect(IDOSLanguage.english.path(
        timetable: timetable,
        endpoint: "Ajax/TrainDetail"
    ) == "/en/vlaky/Ajax/TrainDetail")
    #expect(IDOSLanguage.czech.path(
        timetable: timetable,
        endpoint: "Ajax/TrainDetail"
    ) == "/vlaky/Ajax/TrainDetail")
    #expect(IDOSLanguage.english.path(
        timetable: timetable,
        endpoint: "spojeni/kalendar"
    ) == "/en/vlaky/spojeni/kalendar")
    #expect(IDOSLanguage.czech.path(
        timetable: timetable,
        endpoint: "spojeni/kalendar"
    ) == "/vlaky/spojeni/kalendar")
}

@Test func timetableValidityParserReadsInclusiveIDOSSearchRange() throws {
    let html = """
    <script>
    var params = new Conn.ConnFormParams(new Date('12/14/2025'), new Date('12/12/2026'), '/vlaky/Ajax/');
    </script>
    """
    let validity = try #require(IDOSTimetableValidityParser.parse(html: html))
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Prague")!

    #expect(calendar.dateComponents([.year, .month, .day], from: validity.validFrom) == DateComponents(
        year: 2025,
        month: 12,
        day: 14
    ))
    #expect(calendar.dateComponents([.year, .month, .day], from: validity.validThrough) == DateComponents(
        year: 2026,
        month: 12,
        day: 12
    ))
}

@Test func connectionFormParserReadsIDOSCombinationIdentifier() {
    let html = """
    <script>
    var params = new Conn.ConnFormParams(
        new Date('12/14/2025'), new Date('12/12/2026'), '/en/vlaky/Ajax/',
        {"advanced":{"maximumChanges":4}}, 50, '1', 'Vlak', 'VlakBusMHDVSECZ', false
    );
    </script>
    """

    #expect(IDOSConnectionFormParser.combinationID(in: html) == "Vlak")
    #expect(IDOSConnectionFormParser.combinationID(in: "<html></html>") == nil)
}

@Test func serviceDateLimitsParserReadsExactIDOSMonthStates() throws {
    let august = Array(repeating: 2, count: 26) + [1, 0, 1, 0, 1]
    let september = Array(repeating: 1, count: 30)
    let script = """
    this._startDay.setFullYear(2026,7,27);
    this._aiDateLim = new Array(
        new Array(\(august.map(String.init).joined(separator: ", "))),
        new Array(\(september.map(String.init).joined(separator: ", ")))
    );
    this._actMonthIndex = 0;
    """
    let limits = try #require(IDOSServiceDateLimitsParser.parse(script: script))
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Prague")!
    let date: (Int, Int, Int) -> Date = { year, month, day in
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    #expect(calendar.dateComponents([.year, .month, .day], from: limits.referenceDate) == DateComponents(
        year: 2026,
        month: 8,
        day: 27
    ))
    #expect(limits.days.count == 61)
    #expect(limits.firstDate == date(2026, 8, 1))
    #expect(limits.lastDate == date(2026, 9, 30))
    #expect(limits.status(on: date(2026, 8, 26)) == .informationUnavailable)
    #expect(limits.status(on: date(2026, 8, 27)) == .runs)
    #expect(limits.status(on: date(2026, 8, 28)) == .doesNotRun)
    #expect(limits.status(on: date(2026, 9, 30)) == .runs)
    #expect(limits.status(on: date(2026, 10, 1)) == nil)
}

@Test func serviceDateLimitsParserRejectsIncompleteMonthsAndUnknownStates() {
    let incomplete = """
    this._startDay.setFullYear(2026,7,27);
    this._aiDateLim = new Array(new Array(1, 0));
    """
    let unknownState = """
    this._startDay.setFullYear(2026,8,1);
    this._aiDateLim = new Array(new Array(3, \(Array(repeating: 1, count: 29).map(String.init).joined(separator: ", "))));
    """

    #expect(IDOSServiceDateLimitsParser.parse(script: incomplete) == nil)
    #expect(IDOSServiceDateLimitsParser.parse(script: unknownState) == nil)
}

@Test func serviceDetailParserReadsCzechStopMetadata() throws {
    let html = """
    <div id="train-detail-151">
      <p class="line-top-date print-only">Odjezd z výchozí stanice <strong>18.6.2026</strong></p>
      <h1 title="vlak"><span>RJ 1051 RegioJet</span></h1>
      <ul class="reset line-itinerary">
        <li class="item" title="Omezen&#237; provozu">
          <span class="arrival"><span class="label out"></span>11:53</span>
          <span class="departure"><span class="label out"></span>12:04</span>
          <strong class="name">Praha hl.n.</strong>
          <span title="přestup na Metro">#</span>
          <button title="Kliknutím se aktualizuje poloha spoje."></button>
          <span class="fixed-codes">
            <span title="tar. pásmo">1,2</span>
            <span title="stanoviště">2</span>
            <span title="kolej">4</span>
            <span title="nástupiště/kolej">2/4</span>
          </span>
          <span class="distance"><span class="label out"></span>7 km</span>
        </li>
      </ul>
      <ul class="reset messages"></ul>
      <ul class="reset line-share"></ul>
    </div>
    """

    let detail = try #require(IDOSServiceDetailParser.parse(
        html: html,
        id: "vlaky:0-74552-18.06.2026 12:04:00",
        timetable: IDOSTimetable(slug: "vlaky", displayName: "Trains")
    ))
    let stop = try #require(detail.stops.first)

    #expect(stop.tariffZone == "1,2")
    #expect(stop.platform == "2")
    #expect(stop.track == "4")
    #expect(stop.platformTrack == "2/4")
    #expect(stop.notes == ["Omezení provozu", "přestup na Metro"])
}

@Test(arguments: ["zóna", "zone"])
func serviceDetailParserKeepsODISZoneValuesSeparateFromStopNotes(title: String) throws {
    let html = """
    <h1><span>Bus</span></h1>
    <ul class="reset line-itinerary">
      <li class="item">
        <strong class="name">Svinov,nádraží</strong>
        <span title="přestup na vlak">õ</span>
        <span class="fixed-codes">
          <span title="nástupiště">N1</span>
          <span title="\(title)">1-2</span>
        </span>
      </li>
      <li class="item">
        <strong class="name">Další zastávka</strong>
        <span title="\(title)"></span>
      </li>
    </ul>
    """
    let detail = try #require(IDOSServiceDetailParser.parse(
        html: html, id: "odis:2-6919-17.12.2026 14:53:00"
    ))
    let stop = try #require(detail.stops.first)
    #expect(stop.tariffZone == "1-2")
    #expect(stop.platform == "N1")
    #expect(stop.notes == ["přestup na vlak"])
    let empty = try #require(detail.stops.last)
    #expect(empty.tariffZone == nil)
    #expect(empty.notes.isEmpty)
}

@Test func connectionFareDetailUsesTheCurrentIDOfThePermanentLink() throws {
    let html = """
    <script>var connResult = new Conn.ConnResult(params, null, {
      "handle":22,"connData":[{"connId":81}],"searchItem":{"sCombId":"FMCz","oConn":{"oUserInput":{
        "dtSearchDate":"2026-11-30T13:38:00","oFrom":{"sName":"Frýdek,Na Veselé"},"oTo":{"sName":"Místek,Ostravská"}
      }}}
    });</script>
    """
    let fields = try #require(IDOSConnectionParser.fareDetailForm(in: html))
    #expect(Dictionary(uniqueKeysWithValues: fields.map { ($0.name, $0.value ?? "") }) == [
        "handle": "22", "connId": "81", "absCombId": "FMCz", "searchDate": "2026-11-30T13:38:00",
        "from": "Frýdek,Na Veselé", "to": "Místek,Ostravská", "isSelected": "false", "isMc": "false",
    ])
    #expect(IDOSConnectionParser.fareDetailForm(in: html.replacingOccurrences(
        of: #"{"connId":81}"#, with: #"{"connId":81},{"connId":82}"#
    )) == nil)
}

@Test func detailedTrafficRestrictionsKeepProviderLinksInConnectionAndServiceDetails() throws {
    let notice = """
    <ul class="reset messages">
      <li class="message-red">
        <h3>Omezen&#237; provozu</h3>
        <ul>
          <li>Na trase je omezení provozu: <a href="/omezeni/25773">Sedlnice – Mošnov</a></li>
          <li class="remarks-list__item">České dráhy, a.s.</li>
        </ul>
      </li>
    </ul>
    """
    let url = try #require(URL(string: "https://idos.cz/vlaky/spojeni/prehled/"))
    let link = try #require(URL(string: "https://idos.cz/omezeni/25773"))
    let restriction = TransitConnectionInformation(
        text: "Na trase je omezení provozu: Sedlnice – Mošnov",
        links: [.init(label: "Sedlnice – Mošnov", url: link)]
    )

    let json = try JSONSerialization.data(withJSONObject: ["content": notice + notice])
    let response = Data("idosCallback(".utf8) + json + Data(");".utf8)
    let itinerary = TransitConnection(
        timetableIdentifier: "vlaky", id: "81", departureTime: "19:02", departureStation: "Frýdek-Místek",
        arrivalTime: "19:54", arrivalStation: "Veřovice", duration: "52 min", legs: []
    )
    let connection = try IDOSConnectionParser.details(
        fromDetailResponse: response, relativeTo: url, connection: itinerary
    )
    #expect(connection.connection == itinerary)
    #expect(connection.trafficRestrictions == [restriction])
    #expect(connection.information == [TransitConnectionInformation(text: "České dráhy, a.s.")])

    let service = try #require(IDOSServiceDetailParser.parse(
        html: """
        <h1 title="local train"><span>S4 (Os 3008)</span></h1>
        <li class="item active"><strong class="name">Mošnov,Ostrava Airport</strong></li>
        \(notice)
        <ul class="reset line-share"></ul>
        """,
        id: "vlaky:0-73230-30.11.2026 16:19:00",
        relativeTo: url
    ))
    #expect(service.trafficRestrictions == [restriction])
    #expect(service.information.contains(restriction.text))
    #expect(try JSONDecoder().decode(TransitServiceDetail.self, from: JSONEncoder().encode(service)) == service)
}

@Test func connectionFareDetailsKeepSectionsAndTheirOwnTariffsInOrder() throws {
    let html = """
    <p>Service information mentioning a different tariff</p>
    <ul style="display: none">
      <li class="result-connection-fare__item result-connection-fare__item--margin-bottom">
        <table><tbody>
          <tr><th>Úsek:</th><td>Fr&#253;dek,Na Vesel&#233; &gt; Frýdek,žel.st.</td></tr>
          <tr><th>Tarif:</th><td>20 Kč, Tarif MHD Frýdek-Místek (hotovost nebo platebn&#237; karta)</td></tr>
        </tbody></table>
      </li>
      <li class="result-connection-fare__item">
        <table><tbody>
          <tr><th>Úsek:</th><td>Frýdek,žel.st. &gt; Místek,Ostravská</td></tr>
          <tr><th>Tarif:</th><td><strong>20 Kč</strong>, Tarif MHD Frýdek-Místek</td></tr>
          <tr><th>Tarif:</th><td>60 Kč, Denní jízdenka</td></tr>
        </tbody></table>
      </li>
    </ul>
    """
    let json = try JSONSerialization.data(withJSONObject: ["content": html])
    let response = Data("idosCallback(".utf8) + json + Data(");".utf8)
    let url = try #require(URL(string: "https://idos.cz/frydekmistek/spojeni/prehled/"))
    #expect(try IDOSConnectionParser.details(fromDetailResponse: response, relativeTo: url).fares == [
        TransitConnectionFare(
            section: "Frýdek,Na Veselé > Frýdek,žel.st.",
            tariffs: ["20 Kč, Tarif MHD Frýdek-Místek (hotovost nebo platební karta)"]
        ),
        TransitConnectionFare(
            section: "Frýdek,žel.st. > Místek,Ostravská",
            tariffs: ["20 Kč, Tarif MHD Frýdek-Místek", "60 Kč, Denní jízdenka"]
        ),
    ])
    #expect(try IDOSConnectionParser.details(fromDetailResponse: Data(
        #"idosCallback({"content":"<div>Service information only</div>","hasError":false});"#.utf8
    ), relativeTo: url) == TransitConnectionDetail())
    #expect(throws: IDOSError.self) {
        try IDOSConnectionParser.details(fromDetailResponse: Data(
            #"idosCallback({"content":null,"error":"Connection expired","hasError":true});"#.utf8
        ), relativeTo: url)
    }
}


@Test func connectionDetailsRetainSharedRemarksAndTheirClickableLabels() throws {
    let operatorInformation = """
    <li class="remarks-list__item">
      <img title="Dopravce" class="remarks-list__bullet" />
      <a href="http://www.slezsko.transdev.cz">Transdev Slezsko a.s.</a>; Fr&#253;dek-M&#237;stek; 602 554 902
    </li>
    """
    let html = """
    <ul class="remarks-list">
      \(operatorInformation)
      <li class="remarks-list__item">Výluka: <a href="/upozorneni/?a=1&amp;b=2">podrobnosti</a> a <a href="javascript:;">trasa</a></li>
      \(operatorInformation)
    </ul>
    <p title="Platí jen pro jeden spoj">Nezobrazovat jako poznámku o spojení.</p>
    """
    let url = try #require(URL(string: "https://idos.cz/frydekmistek/spojeni/prehled/"))
    let payload = try JSONSerialization.data(withJSONObject: ["content": html])
    let detail = try IDOSConnectionParser.details(
        fromDetailResponse: Data("idosCallback(".utf8) + payload + Data(");".utf8),
        relativeTo: url
    )
    #expect(detail.fares.isEmpty)
    #expect(detail.information.map(\.text) == [
        "Transdev Slezsko a.s.; Frýdek-Místek; 602 554 902",
        "Výluka: podrobnosti a trasa",
    ])
    #expect(detail.information.map(\.links).map { $0.map(\.label) } == [["Transdev Slezsko a.s."], ["podrobnosti"]])
    #expect(detail.information.flatMap(\.links).map { $0.url.absoluteString } == [
        "http://www.slezsko.transdev.cz",
        "https://idos.cz/upozorneni/?a=1&b=2",
    ])
}
