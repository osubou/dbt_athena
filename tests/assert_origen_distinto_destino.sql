select
    id_reserva,
    origen,
    destino
from {{ ref('stg_reservas') }}
where origen = destino