/// <summary>Outstanding proposed hours per date and skill for the CPO "new request" layer (uses the Overlay key of table 50623).</summary>
query 50610 "Floating Proposed Skill Hours"
{
    QueryType = Normal;
    Caption = 'Floating Proposed Skill Hours';

    elements
    {
        dataitem(FloatingRequest; "Floating Request")
        {
            column(Status; Status)
            {
            }
            column(ProposedDate; "Proposed Date")
            {
            }
            column(Skill; Skill)
            {
            }
            column(RequiredHours; "Required Hours")
            {
                Method = Sum;
            }
        }
    }
}
