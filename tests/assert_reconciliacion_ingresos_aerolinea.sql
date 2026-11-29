with staging as (
    select coalesce(round(sum(precio_usd), 2), 0) as total_stg
    from {{ ref('stg_reservas') }}
    -- Si mart_ingresos_aerolinea filtra solo reservas confirmadas, descomenta la siguiente línea:
    -- where estado_reserva = 'CONFIRMED'
),
mart as (
    select coalesce(round(sum(ingresos_totales_usd), 2), 0) as total_mart
    from {{ ref('mart_ingresos_aerolinea') }}
)

select
    staging.total_stg,
    mart.total_mart,
    abs(staging.total_stg - mart.total_mart) as diferencia
from staging
cross join mart
where abs(staging.total_stg - mart.total_mart) > 0.01