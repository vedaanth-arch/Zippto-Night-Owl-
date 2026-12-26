// Zippto Night Owl | Power Query M | paste into a NEW blank query.
// Name the new query Dashboard_Fact. Keep existing input queries unchanged,
// except preserve orders[created_at] as original TEXT before automatic type conversion.
// Input queries exactly as seen in your model: orders, stores,
// experiment_assignment, cost_rider_by_hour, Query (cost_sheet.json).
// Updated refund linkage: screenshot shows order IDs with a trailing -R.
// Validate ALL canonical refund rows resolve to a unique delivered original
// with matching customer/store/city before using the original order's timestamp.
// If this validation fails, stop and investigate rather than silently dropping refunds.
// Refund GMV is deducted at the original delivery's date/hour/city; only
// refunds observed before Cutoff are included. Fee/discount reversal is not assumed.
let
    Launch = #date(2026, 9, 28),
    LastNight = #date(2026, 11, 23),
    Cutoff = #datetime(2026, 11, 24, 0, 0, 0),

    ToText = (v as any) as nullable text =>
        if v = null then null else Text.Trim(Text.From(v, "en-US")),
    ToNumber = (v as any) as nullable number =>
        if v = null or v = "" then null else try Number.From(v, "en-US") otherwise null,
    ToFlag = (v as any) as nullable logical =>
        if v = null then null else
        let t = Text.Lower(Text.Trim(Text.From(v)))
        in if List.Contains({"true", "1", "yes"}, t) then true
           else if List.Contains({"false", "0", "no"}, t) then false else null,
    NormalizeCity = (v as any) as nullable text =>
        let t = if v = null then "" else Text.Lower(Text.Trim(Text.From(v)))
        in
            if List.Contains({"bengaluru","bangalore","blr"},t) then "Bengaluru"
            else if List.Contains({"mumbai","bombay","bom"},t) then "Mumbai"
            else if List.Contains({"gurugram","gurgaon","ggn"},t) then "Gurugram"
            else if List.Contains({"hyderabad","hyd"},t) then "Hyderabad"
            else null,
    // Look for a trailing Z or a signed HH:MM / HHMM timezone offset.
    HasZone = (v as nullable text) as logical =>
        if v = null then false else
        let t = Text.Trim(v),
            s6 = if Text.Length(t)>=6 then Text.End(t,6) else "",
            s5 = if Text.Length(t)>=5 then Text.End(t,5) else "",
            z6 = Text.Length(s6)=6 and List.Contains({"+","-"},Text.Start(s6,1))
                 and Text.Middle(s6,3,1)=":",
            z5 = Text.Length(s5)=5 and List.Contains({"+","-"},Text.Start(s5,1))
                 and (try Number.FromText(Text.End(s5,4)) otherwise null)<>null
        in Text.EndsWith(Text.Upper(t),"Z") or z6 or z5,
    ToIST = (v as any) as nullable datetime =>
        if v = null then null
        else if not Value.Is(v,type text) then error "created_at must be original text. Remove its earlier date/time type conversion."
        else
            let t = Text.Trim(v),
                s5 = if Text.Length(t)>=5 then Text.End(t,5) else "",
                compact = Text.Length(s5)=5 and List.Contains({"+","-"},Text.Start(s5,1))
                          and (try Number.FromText(Text.End(s5,4)) otherwise null)<>null,
                normalized = if compact then Text.Start(t,Text.Length(t)-2)&":"&Text.End(t,2) else t
            in
                try
                    if HasZone(t) then DateTimeZone.RemoveZone(
                        DateTimeZone.SwitchZone(DateTimeZone.FromText(normalized,[Culture="en-US"]),5,30))
                    else DateTime.FromText(t,[Culture="en-US"])
                otherwise null,
    Assert = (condition as logical, message as text, value as any) as any =>
        if condition then value else error Error.Record("M5 Validation",message),

    // 1. M1 cleaning: verify raw timestamp representation and raw row count.
    RawOrders = #"orders",
    RawCheck = Assert(
        Table.RowCount(RawOrders)=340249 and
        List.AllTrue(List.Transform(Table.Column(RawOrders,"created_at"),each _=null or Value.Is(_,type text))),
        "Expected 340,249 raw rows with original created_at text. Check orders' Applied Steps and remove the timestamp Changed Type conversion.",
        RawOrders),
    ZoneCheck = Assert(
        List.Count(List.Select(Table.Column(RawCheck,"created_at"),each HasZone(_)))=102224,
        "Original timezone suffix count should be 102,224. Stop: raw UTC/IST text may have been altered during import.",
        RawCheck),
    ExactDedup = Table.Distinct(ZoneCheck),
    TestFlag = Table.TransformColumns(ExactDedup,{{"is_test",ToFlag,type nullable logical}}),
    NonTest = Table.SelectRows(TestFlag,each [is_test]=false),
    OrderTypes = Table.TransformColumns(NonTest,{
        {"order_id", ToText, type nullable text},
        {"customer_id", ToText, type nullable text},
        {"store_id", ToText, type nullable text},
        {"rider_id", ToText, type nullable text},
        {"city", NormalizeCity, type nullable text},
        {"created_at", ToIST, type nullable datetime},
        {"status", each if _=null then null else Text.Upper(Text.Trim(Text.From(_))),type nullable text},
        {"gmv", ToNumber,type nullable number},
        {"discount", ToNumber,type nullable number},
        {"delivery_fee", ToNumber,type nullable number},
        {"promised_minutes", ToNumber,type nullable number},
        {"delivered_minutes", ToNumber,type nullable number}
    }),
    BusinessColumns = {
        "order_id","customer_id","store_id","rider_id","city","created_at",
        "status","gmv","discount","delivery_fee","promo_code",
        "promised_minutes","delivered_minutes"
    },
    Canonical0 = Table.Buffer(Table.Distinct(Table.SelectColumns(OrderTypes,BusinessColumns))),
    Canonical = Assert(
        Table.RowCount(Canonical0)=335647 and
        Table.RowCount(Table.Distinct(Canonical0,{"order_id"}))=335647 and
        Table.RowCount(Table.SelectRows(Canonical0,each [created_at]=null or [city]=null or [order_id]=null))=0 and
        Table.RowCount(Table.SelectRows(Canonical0,each [status]="DELIVERED" and
            ([gmv]=null or [discount]=null or [delivery_fee]=null or
             [promised_minutes]=null or [delivered_minutes]=null)))=0 and
        Table.RowCount(Table.SelectRows(Canonical0,each [status]="DELIVERED"))=316981,
        "Canonical data does not reconcile to M1: expected 335,647 unique records and 316,981 delivered. Check input types/duplicates/timezone.",
        Canonical0),
    CanonicalIST = Table.RenameColumns(Canonical,{{"created_at","created_at_ist"}}),

    // 2. Dimensions and verified cost sheet.
    Assign0 = Table.TransformColumns(Table.SelectColumns(#"experiment_assignment",{"customer_id","experiment_group"}),{
        {"customer_id",ToText,type nullable text},
        {"experiment_group",each if _=null then null else Text.Lower(Text.Trim(Text.From(_))),type nullable text}
    }),
    Assign = Table.Buffer(Assert(
        Table.RowCount(Assign0)=42000 and
        Table.RowCount(Table.Distinct(Assign0,{"customer_id"}))=42000 and
        Table.RowCount(Table.SelectRows(Assign0,each [customer_id]=null or
            not List.Contains({"control","free_delivery"},[experiment_group])))=0,
        "Experiment assignments must contain 42,000 unique valid customers.",
        Assign0)),
    Store0 = Table.TransformColumns(Table.SelectColumns(#"stores",{"store_id","city","night_enabled"}),{
        {"store_id",ToText,type nullable text},
        {"city",NormalizeCity,type nullable text},
        {"night_enabled",ToFlag,type nullable logical}
    }),
    StoreDim = Table.Buffer(Assert(
        Table.RowCount(Store0)=Table.RowCount(Table.Distinct(Store0,{"store_id"})) and
        Table.RowCount(Table.SelectRows(Store0,each [store_id]=null or [city]=null or [night_enabled]=null))=0,
        "Store ID, city or night_enabled values are invalid or duplicated.",Store0)),
    EligibleStores = Assert(
        Table.RowCount(Table.SelectRows(StoreDim,each [night_enabled]=true))=16,
        "Expected 16 night-enabled stores; validate stores.csv.",Table.SelectRows(StoreDim,each [night_enabled]=true)),
    Rider0 = Table.TransformColumns(Table.SelectColumns(#"cost_rider_by_hour",{"hour","rider_cost_per_order"}),{
        {"hour",ToNumber,type nullable number},
        {"rider_cost_per_order",ToNumber,type nullable number}
    }),
    RiderCost = Table.Buffer(Assert(
        Table.RowCount(Rider0)=24 and List.Count(List.Distinct(Rider0[hour]))=24 and
        List.AllTrue(List.Transform({0..23},each List.Contains(Rider0[hour],_))) and
        Table.RowCount(Table.SelectRows(Rider0,each [rider_cost_per_order]=null or [rider_cost_per_order]<0))=0,
        "Rider cost table must contain exactly one valid rate for each hour 0–23.",Rider0)),
    CostTable = #"Query",
    CostRecord = Assert(Table.RowCount(CostTable)=1,
        "Query must be the one-row cost_sheet.json table.",CostTable){0},
    GoodsRate = ToNumber(CostRecord[gross_margin_on_goods]),
    PackagingRate = ToNumber(CostRecord[packaging_cost_per_order]),
    StoreCost = ToNumber(CostRecord[night_store_cost_per_store_per_night_inr]),
    CostOK = Assert(GoodsRate=0.22 and PackagingRate=7 and StoreCost=2300,
        "Cost parameters differ from the verified cost sheet.",true),

    // 3. Validate the -R original-order linkage before attributing refund events.
    // One canonical order_id per original was already established above.
    DeliveredSource = Table.SelectRows(CanonicalIST,each [status]="DELIVERED" and [created_at_ist]<Cutoff),
    RefundSource = Table.SelectRows(CanonicalIST,each [status]="REFUNDED" and [created_at_ist]<Cutoff),
    RefundKey = Table.AddColumn(RefundSource,"original_order_id",each
        if [order_id]<>null and Text.EndsWith([order_id],"-R",Comparer.OrdinalIgnoreCase)
        then Text.Start([order_id],Text.Length([order_id])-2)
        else null,type nullable text),
    OriginalLookup = Table.SelectColumns(DeliveredSource,{
        "order_id","customer_id","store_id","rider_id","city","created_at_ist","gmv"}),
    MatchRefund = Table.NestedJoin(RefundKey,{"original_order_id"},OriginalLookup,{"order_id"},"original",JoinKind.LeftOuter),
    ExpandOriginal = Table.Buffer(Table.ExpandTableColumn(MatchRefund,"original",
        {"order_id","customer_id","store_id","rider_id","city","created_at_ist","gmv"},
        {"matched_order_id","matched_customer_id","matched_store_id","matched_rider_id",
         "matched_city","matched_created_at_ist","matched_gmv"})),
    RefundLinkOK = Assert(
        Table.RowCount(RefundSource)=10005 and Table.RowCount(ExpandOriginal)=10005 and
        Table.RowCount(Table.SelectRows(ExpandOriginal,each
            [original_order_id]=null or [matched_order_id]=null or
            [customer_id]<>[matched_customer_id] or [store_id]<>[matched_store_id] or
            [city]<>[matched_city] or [gmv]=null or [gmv]>=0 or
            [matched_gmv]=null or -[gmv]>[matched_gmv]))=0,
        "Refund linkage validation failed: expected all 10,005 signed refunds to match a delivered original through -R with the same customer/store/city. Check refund ID rule and mismatches.",
        true),
    // Retain the negative refund amount, but attribute it to the original
    // delivered order's time/place/customer. No delivery count/cost on refunds.
    RefundRecords = if RefundLinkOK then Table.AddColumn(ExpandOriginal,"mapped_row",each [
        order_id=[order_id],customer_id=[matched_customer_id],store_id=[matched_store_id],
        rider_id=[matched_rider_id],city=[matched_city],created_at_ist=[matched_created_at_ist],
        status="REFUNDED",gmv=[gmv],discount=[discount],delivery_fee=[delivery_fee],
        promo_code=[promo_code],promised_minutes=[promised_minutes],delivered_minutes=[delivered_minutes]
    ],type record) else error "Refund linkage failed",
    MappedRefunds = Table.FromRecords(RefundRecords[mapped_row],Table.ColumnNames(CanonicalIST),MissingField.UseNull),
    Events0 = if CostOK and RefundLinkOK then Table.Combine({DeliveredSource,MappedRefunds})
        else error "Invalid cost model or refund linkage",
    DateAdded = Table.AddColumn(Events0,"order_date",each Date.From([created_at_ist]),type date),
    HourAdded = Table.AddColumn(DateAdded,"hour_ist",each Time.Hour(Time.From([created_at_ist])),Int64.Type),
    JoinGroup = Table.NestedJoin(HourAdded,{"customer_id"},Assign,{"customer_id"},"assignment",JoinKind.LeftOuter),
    ExpandGroup = Table.ExpandTableColumn(JoinGroup,"assignment",{"experiment_group"},{"experiment_group"}),
    Groups = Table.ReplaceValue(ExpandGroup,null,"unassigned",Replacer.ReplaceValue,{"experiment_group"}),
    JoinRider = Table.NestedJoin(Groups,{"hour_ist"},RiderCost,{"hour"},"rider_rate",JoinKind.LeftOuter),
    ExpandRider = Table.ExpandTableColumn(JoinRider,"rider_rate",{"rider_cost_per_order"},{"rider_rate"}),
    NightDelivered = Table.SelectRows(ExpandRider,each [status]="DELIVERED" and [order_date]>=Launch
        and [order_date]<=LastNight and [hour_ist]<4),
    NightCounts = Table.Buffer(Table.Group(NightDelivered,{"store_id","order_date"},
        {{"night_order_count",each Table.RowCount(_),Int64.Type}})),
    PostDelivered = Table.SelectRows(ExpandRider,each [status]="DELIVERED" and [order_date]>=Launch),
    CountsOK = Assert(Table.RowCount(PostDelivered)=173726 and Table.RowCount(NightDelivered)=29343,
        "Post-launch order count failed: expected 173,726 total and 29,343 night orders.",true),

    // 4. All store-nights, including nights without orders.
    DateList = List.Dates(Launch,Duration.Days(LastNight-Launch)+1,#duration(1,0,0,0)),
    StoreDates = Table.AddColumn(EligibleStores,"order_date",each DateList,type list),
    Calendar = Table.Buffer(Table.TransformColumnTypes(Table.ExpandListColumn(StoreDates,"order_date"),{{"order_date",type date}})),
    NightEligibility = Table.NestedJoin(NightCounts,{"store_id","order_date"},Calendar,
        {"store_id","order_date"},"eligible",JoinKind.LeftAnti),
    ValidEligibility = Assert(Table.RowCount(NightEligibility)=0,
        "A delivered night order is outside the eligible store-night calendar.",true),
    StoreDateCounts = Table.NestedJoin(Calendar,{"store_id","order_date"},NightCounts,
        {"store_id","order_date"},"activity",JoinKind.LeftOuter),
    StoreDateExpand = Table.ExpandTableColumn(StoreDateCounts,"activity",{"night_order_count"},{"night_order_count"}),
    StoreDateCost = Table.AddColumn(StoreDateExpand,"store_cost_per_order",each
        if [night_order_count]=null or [night_order_count]=0 then 0
        else StoreCost/[night_order_count],type number),
    JoinFixed = if CountsOK and ValidEligibility then
        Table.NestedJoin(ExpandRider,{"store_id","order_date"},StoreDateCost,{"store_id","order_date"},"fixed_rate",JoinKind.LeftOuter)
        else error "M1 reconciliation failed",
    ExpandFixed = Table.ExpandTableColumn(JoinFixed,"fixed_rate",{"store_cost_per_order"},{"store_cost_per_order"}),

    // 5. Additive transaction measures; refunds never count as deliveries.
    OrderFlag = Table.AddColumn(ExpandFixed,"delivered_orders",each if [status]="DELIVERED" then 1 else 0,Int64.Type),
    OnTimeFlag = Table.AddColumn(OrderFlag,"on_time_orders",each if [status]="DELIVERED" and [delivered_minutes]<=[promised_minutes] then 1 else 0,Int64.Type),
    Gross = Table.AddColumn(OnTimeFlag,"gross_gmv",each if [status]="DELIVERED" then [gmv] else 0,type number),
    Refund = Table.AddColumn(Gross,"refund_gmv",each if [status]="REFUNDED" then -[gmv] else 0,type number),
    OrderDiscount = Table.AddColumn(Refund,"order_discount",each if [status]="DELIVERED" then [discount] else 0,type number),
    DeliveryFee = Table.AddColumn(OrderDiscount,"order_delivery_fee",each if [status]="DELIVERED" then [delivery_fee] else 0,type number),
    Packaging = Table.AddColumn(DeliveryFee,"packaging_cost",each if [status]="DELIVERED" then PackagingRate else 0,type number),
    Rider = Table.AddColumn(Packaging,"rider_cost",each if [status]="DELIVERED" then [rider_rate] else 0,type number),
    Fixed = Table.AddColumn(Rider,"night_store_cost",each
        if [status]="DELIVERED" and [hour_ist]<4 and [store_cost_per_order]<>null
        then [store_cost_per_order] else 0,type number),
    RowType = Table.RenameColumns(Fixed,{{"status","row_type"}}),
    LedgerColumns = {"order_id","customer_id","store_id","rider_id","city","created_at_ist","order_date",
       "hour_ist","experiment_group","row_type","delivered_orders","on_time_orders","gross_gmv","refund_gmv",
       "order_discount","order_delivery_fee","packaging_cost","rider_cost","night_store_cost",
       "promised_minutes","delivered_minutes"},
    OrderLedger = Table.SelectColumns(RowType,LedgerColumns),

    // 6. Empty store-night: allocate fixed cost across 4 hour cells and
    // assignment-group weights. No order/customer is fabricated.
    EmptyNights = Table.SelectRows(StoreDateCost,each [night_order_count]=null or [night_order_count]=0),
    GroupSizes = Table.Group(Assign,{"experiment_group"},{{"group_size",each Table.RowCount(_),Int64.Type}}),
    GroupWeights = Table.AddColumn(GroupSizes,"weight",each [group_size]/42000,type number),
    HourList = Table.AddColumn(EmptyNights,"hour_ist",each {0..3},type list),
    EmptyHours = Table.ExpandListColumn(HourList,"hour_ist"),
    GroupList = Table.AddColumn(EmptyHours,"allocation",each GroupWeights,type table),
    EmptyGroups = Table.ExpandTableColumn(GroupList,"allocation",{"experiment_group","weight"},{"experiment_group","weight"}),
    EmptyRecords = Table.AddColumn(EmptyGroups,"ledger",each [
        order_id=null,customer_id=null,store_id=[store_id],rider_id=null,city=[city],
        created_at_ist=DateTime.From([order_date])+#duration(0,[hour_ist],0,0),
        order_date=[order_date],hour_ist=[hour_ist],experiment_group=[experiment_group],
        row_type="STORE_COST_ONLY",delivered_orders=0,on_time_orders=0,gross_gmv=0,refund_gmv=0,
        order_discount=0,order_delivery_fee=0,packaging_cost=0,rider_cost=0,
        night_store_cost=StoreCost/4*[weight],promised_minutes=null,delivered_minutes=null
    ],type record),
    EmptyLedger = Table.FromRecords(EmptyRecords[ledger],LedgerColumns,MissingField.UseNull),
    Ledger = Table.Combine({OrderLedger,EmptyLedger}),

    // 7. Slicer fields and additive financial calculations.
    Daypart = Table.AddColumn(Ledger,"daypart",each if [hour_ist]<4 then "Night" else "Day",type text),
    HourBand = Table.AddColumn(Daypart,"hour_band",each if [hour_ist]<4 then "00:00-04:00"
        else if [hour_ist]<6 then "04:00-06:00" else if [hour_ist]<22 then "06:00-22:00"
        else "22:00-00:00",type text),
    WeekStart = Table.AddColumn(HourBand,"week_start",each Date.StartOfWeek([order_date],Day.Monday),type date),
    LaunchPeriod = Table.AddColumn(WeekStart,"launch_period",each if [order_date]>=Launch then "Post-launch" else "Pre-launch",type text),
    NetGMV = Table.AddColumn(LaunchPeriod,"net_gmv",each [gross_gmv]-[refund_gmv],type number),
    NetRevenue = Table.AddColumn(NetGMV,"net_revenue",each
        GoodsRate*([gross_gmv]-[refund_gmv]-[order_discount])+[order_delivery_fee],type number),
    VariableContribution = Table.AddColumn(NetRevenue,"variable_contribution",each
        [net_revenue]-[packaging_cost]-[rider_cost],type number),
    CM = Table.AddColumn(VariableContribution,"contribution_margin",each
        [variable_contribution]-[night_store_cost],type number),
    FinancialBasis = Table.AddColumn(CM,"financial_basis",each
        "Refunds linked by validated -R original-order ID; fee/discount reversals not assumed",type text),
    FinalTypes = Table.TransformColumnTypes(FinancialBasis,{
        {"order_id",type text},{"customer_id",type text},{"store_id",type text},{"rider_id",type text},
        {"city",type text},{"created_at_ist",type datetime},{"order_date",type date},{"hour_ist",Int64.Type},
        {"experiment_group",type text},{"row_type",type text},{"delivered_orders",Int64.Type},
        {"on_time_orders",Int64.Type},{"gross_gmv",type number},{"refund_gmv",type number},
        {"order_discount",type number},{"order_delivery_fee",type number},{"packaging_cost",type number},
        {"rider_cost",type number},{"night_store_cost",type number},{"promised_minutes",type number},
        {"delivered_minutes",type number},{"net_gmv",type number},{"net_revenue",type number},
        {"variable_contribution",type number},{"contribution_margin",type number}
    }),
    // Costs must reconcile even with empty nights and rounding.
    Result = Assert(Number.Abs(List.Sum(FinalTypes[night_store_cost])-16*57*StoreCost)<0.01,
        "Fixed night costs must reconcile to 16 stores × 57 nights × Rs 2,300.",
        FinalTypes)
in
    Result
