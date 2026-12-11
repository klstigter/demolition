codeunit 50612 "General Planning Utilities"
{
    /// <summary>
    /// Converts a Date to Integer in YYYYMMDD format
    /// </summary>
    /// <param name="InputDate">The date to convert</param>
    /// <returns>Integer in YYYYMMDD format (e.g., 20251222 for December 22, 2025)</returns>
    procedure DateToInteger(InputDate: Date): Integer
    var
        Year: Integer;
        Month: Integer;
        Day: Integer;
    begin
        if InputDate = 0D then
            exit(0);

        Year := Date2DMY(InputDate, 3);
        Month := Date2DMY(InputDate, 2);
        Day := Date2DMY(InputDate, 1);

        exit((Year * 10000) + (Month * 100) + Day);
    end;

    /// <summary>
    /// Converts an Integer in YYYYMMDD format back to Date
    /// </summary>
    /// <param name="InputInteger">Integer in YYYYMMDD format</param>
    /// <returns>Date value</returns>
    procedure IntegerToDate(InputInteger: Integer): Date
    var
        Year: Integer;
        Month: Integer;
        Day: Integer;
    begin
        if InputInteger = 0 then
            exit(0D);

        Year := InputInteger div 10000;
        Month := (InputInteger mod 10000) div 100;
        Day := InputInteger mod 100;

        exit(DMY2Date(Day, Month, Year));
    end;


    procedure MapConstraintTypeToDhtmlx(ConstraintType: Enum "Gantt Constraint Type"): text
    begin
        case ConstraintType of
            ConstraintType::"none":
                exit('asap');

            ConstraintType::"Must Start On":
                exit('mso');

            ConstraintType::"Must Finish On":
                exit('mfo');

            ConstraintType::"Start No Earlier Than":
                exit('snet');

            ConstraintType::"Start No Later Than":
                exit('snlt');

            ConstraintType::"Finish No Earlier Than":
                exit('fnet');

            ConstraintType::"Finish No Later Than":
                exit('fnlt');

            else
                exit('');
        end;
    end;
    /*
        procedure MapConstraintTypeToDhtmlx(ConstraintType: Enum "Gantt Constraint Type"): Text
        begin
            case ConstraintType of
                ConstraintType::"Must Start On":
                    exit('must_start_on');

                ConstraintType::"Must Finish On":
                    exit('must_finish_on');

                ConstraintType::"Start No Earlier Than":
                    exit('start_no_earlier_than');

                ConstraintType::"Start No Later Than":
                    exit('start_no_later_than');

                ConstraintType::"Finish No Earlier Than":
                    exit('finish_no_earlier_than');

                ConstraintType::"Finish No Later Than":
                    exit('finish_no_later_than');

                else
                    exit('');
            end;
        end;
        */

    procedure DayPlanningFulFillment(pDayPlanning: Record "Day Planning";
                                     PartType: Option "Requested","Assigned","Realized";
                                     var CalculatedHours: Decimal;
                                     var Capacity: Decimal): Boolean
    var
        Resource: Record Resource;
        //DayPlanning: Record "Day Planning";
        ResourceNo: Code[20];
        WorkingMinutes: Decimal;
        CapacityIsUsed: boolean;
    begin
        case PartType of
            PartType::Requested:
                ResourceNo := pDayPlanning."Requested Resource No.";
            PartType::Assigned,
            PartType::Realized:
                ResourceNo := pDayPlanning."Assigned Resource No.";
        end;
        // Hours depend only on start/end and non working minutes, never on the resource no.
        WorkingMinutes := GetWorkingMinutes(pDayPlanning, PartType);

        CalculatedHours += WorkingMinutes / 60;
        // Without a resource there is no capacity to compare against (Requested keeps the check, see below)
        if (ResourceNo = '') and (PartType <> PartType::Requested) then
            exit(false);
        // Find Capacity Entry per DayPlanning Date and Resource No.
        pDayPlanning.CalcFields(Capacity);
        Capacity := pDayPlanning.Capacity;

        CapacityIsUsed := CalculatedHours >= Capacity;
        exit(CapacityIsUsed);
    end;

    local procedure GetWorkingMinutes(DayPlanning: Record "Day Planning"; PartType: Option "Requested","Assigned","Realized"): Decimal
    var
        WorkingMinutes: Decimal;
        EndTime: Time;
        StarTime: Time;
        NonWorkingMinutes: Integer;
    begin
        case PartType of
            PartType::Requested:
                begin
                    EndTime := DayPlanning."End Time Requested";
                    StarTime := DayPlanning."Start Time Requested";
                    NonWorkingMinutes := DayPlanning."Idle Minutes Requested";
                end;
            PartType::Assigned,
            PartType::Realized:
                begin
                    EndTime := DayPlanning."End Time Assigned";
                    StarTime := DayPlanning."Start Time Assigned";
                    NonWorkingMinutes := DayPlanning."Idle Minutes Assigned";
                end;
        end;
        WorkingMinutes := (EndTime - StarTime) div 60000;
        WorkingMinutes := WorkingMinutes - NonWorkingMinutes;
        exit(WorkingMinutes);
    end;

    /// <summary>Filter tooltip text: "No. - Description" when the filter is a single existing Job, else the filter as-is.</summary>
    procedure GetJobFilterCaption(pJobFilter: Text): Text
    var
        Job: Record Job;
    begin
        if (pJobFilter = '') or (StrLen(pJobFilter) > MaxStrLen(Job."No.")) then
            exit(pJobFilter);
        Job.SetLoadFields(Description);
        if Job.Get(pJobFilter) then
            exit(pJobFilter + ' - ' + Job.Description);
        exit(pJobFilter);
    end;

    /// <summary>Filter tooltip text: "No. - Description" when Job and Job Task filters each name a single existing Job Task, else the Job Task filter as-is.</summary>
    procedure GetJobTaskFilterCaption(pJobFilter: Text; pJobTaskFilter: Text): Text
    var
        JobTask: Record "Job Task";
    begin
        if (pJobFilter = '') or (pJobTaskFilter = '') or (StrLen(pJobFilter) > MaxStrLen(JobTask."Job No.")) or (StrLen(pJobTaskFilter) > MaxStrLen(JobTask."Job Task No.")) then
            exit(pJobTaskFilter);
        JobTask.SetLoadFields(Description);
        if JobTask.Get(pJobFilter, pJobTaskFilter) then
            exit(pJobTaskFilter + ' - ' + JobTask.Description);
        exit(pJobTaskFilter);
    end;
}
