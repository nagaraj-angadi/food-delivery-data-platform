select
    to_number(to_char(d, 'YYYYMMDD'))    as date_key,
    d                                    as date_day,
    year(d)                              as year,
    month(d)                             as month,
    day(d)                               as day_of_month,
    dayname(d)                           as day_name,
    iff(dayofweekiso(d) in (6, 7), 1, 0) as weekend_ind
from (
    select dateadd(day, row_number() over (order by seq4()) - 1, to_date('2026-01-01')) as d
    from table(generator(rowcount => 1096))
)
