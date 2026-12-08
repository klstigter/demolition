enum 50682 "Res. Capacity Entry Type"
{
    Extensible = true;
    ObsoleteState = Pending;
    ObsoleteReason = 'Absence moved to table "Resource Absence". Kept only for the data migration in report "RepairData".';

    value(0; Capacity)
    {
        Caption = 'Capacity';
    }
    value(1; Absence)
    {
        Caption = 'Absence';
    }
}
