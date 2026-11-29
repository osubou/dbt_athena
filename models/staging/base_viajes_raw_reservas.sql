with source as (
        select * from {{ source('viajes_raw', 'reservas') }}
  ),
  renamed as (
      select
          {{ adapter.quote("booking_id") }},
        {{ adapter.quote("booking_date") }},
        {{ adapter.quote("traveler_id") }},
        {{ adapter.quote("origin") }},
        {{ adapter.quote("destination") }},
        {{ adapter.quote("airline") }},
        {{ adapter.quote("fare_amount") }},
        {{ adapter.quote("currency") }},
        {{ adapter.quote("status") }},
        {{ adapter.quote("updated_at") }},
        {{ adapter.quote("partition_0") }},
        {{ adapter.quote("partition_1") }},
        {{ adapter.quote("partition_2") }}

      from source
  )
  select * from renamed
    