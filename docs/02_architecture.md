# Architecture and design decisions

## Components

```mermaid
flowchart LR
    subgraph Source
        G[Python generator]
    end
    subgraph AWS
        I[S3 incoming/]
        A[S3 archive/]
        E[S3 error/]
    end
    subgraph Snowflake
        R[(RAW)] --> S[(STAGING)] --> M[(MARTS)]
        S --> H[(SNAPSHOTS)] --> M
        L[(AUDIT)]
    end
    G --> I
    I -->|Snowpipe / COPY| R
    I --> A
    I --> E
    O[Airflow] -.runs.-> G
    O -.runs.-> S
    O -.writes.-> L
```

## One run of the orders DAG

```mermaid
sequenceDiagram
    participant A as Airflow
    participant S3
    participant SF as Snowflake
    A->>A: generate the files
    A->>S3: upload to incoming/
    S3->>SF: event notification, Snowpipe loads
    A->>SF: wait until file rows = loaded rows
    A->>SF: write the run log
    A->>SF: dbt build (staging, facts, tests)
    A->>S3: move files to archive/
```

## Decisions

| Decision | Reason |
|---|---|
| Batch every 2 hours, no Kafka | The questions are daily reporting, so streaming adds cost without value |
| Snowpipe for orders, COPY for masters | Order files arrive through the day; master files arrive once |
| RAW stores every column as text | A bad value never stops a load; types are applied in staging |
| SCD Type 2 with dbt snapshots | Old orders keep the values that applied when they were placed |
| Two fact tables | An order and an order line have different grains |
| Airflow runs locally | Enough for one person; no server cost |
