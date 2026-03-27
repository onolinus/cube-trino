# Cube Data Model

Semantic layer definitions for Cube Core connected to Trino (Alibaba Cloud EMR + Iceberg).

## Running Locally

```bash
# Start Cube Core
docker compose up -d

# View logs
docker compose logs -f cube

# Stop
docker compose down
```

- **Playground UI**: [http://localhost:4000](http://localhost:4000)
- **SQL API** (for BI tools like Tableau, Power BI, Metabase): `localhost:15432`
  - Username: any string (e.g. `cube`)
  - Password: value of `CUBEJS_API_SECRET` from `.env`

## How to Add a New Cube Model

1. Create a new `.yml` file in the `model/` folder (e.g. `model/products.yml`).
2. Define the cube with `sql_table` pointing to your Silver table.
3. Add measures, dimensions, and joins as needed.
4. Save the file — Cube hot-reloads automatically in dev mode (no restart needed).
5. Open the Playground at `localhost:4000` to verify the new cube appears.

### Example skeleton

```yaml
cubes:
  - name: products
    sql_table: silver.dim_product

    measures:
      - name: total_products
        type: count

    dimensions:
      - name: product_id
        sql: product_id
        type: string
        primary_key: true

      - name: product_name
        sql: product_name
        type: string
```

## Naming Conventions

| Element    | Convention                   | Example              |
|------------|------------------------------|----------------------|
| Cube name  | snake_case, plural or entity | `orders`, `customers`|
| Measures   | `total_`, `avg_`, `pct_`     | `total_revenue`      |
| Dimensions | snake_case, match SQL column | `order_status`       |
| Time dims  | use the date/timestamp col   | `order_date`         |
| Joins      | target cube name             | `orders`             |

## Referencing Silver Tables

- Fact tables: use dynamic catalog via `{COMPILE_CONTEXT.securityContext.catalog}.silver.fct_<name>`
- Dimension tables: `silver.dim_<name>` (uses default catalog from `CUBEJS_DB_PRESTO_CATALOG`)
- The default schema is set via `CUBEJS_DB_SCHEMA=silver` in `.env`

## Files

- **orders.yml** — Fact orders cube with revenue measures, monthly pre-aggregation
- **customers.yml** — Customer dimension cube, joined to orders
