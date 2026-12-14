select transition_hour as saat,
       sum(number_of_passage) as yolculuk
from {{ ref('toplu_ulasim') }}
where dayofweek(cast(transition_date as date)) in (0, 6)
group by transition_hour
