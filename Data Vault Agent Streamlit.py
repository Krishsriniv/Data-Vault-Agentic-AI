import streamlit as st
from snowflake.snowpark.context import get_active_session
import json

st.set_page_config(page_title="Agentic AI Investigation", layout="wide")

MODEL_NAME = "claude-sonnet-4-5"

session = get_active_session()


# -----------------------------------------------------
# Retrieve list of invoices for dropdown
# -----------------------------------------------------
def get_invoice_list():

    df = session.sql("""
        SELECT DISTINCT INVOICE_NUMBER
        FROM VW_INVOICE_SUPPLIER_CONTEXT
        ORDER BY INVOICE_NUMBER
    """)

    rows = df.collect()

    return [r["INVOICE_NUMBER"] for r in rows]


# -----------------------------------------------------
# Retrieve selected invoice
# -----------------------------------------------------
def get_invoice_context(invoice_number):

    df = session.sql(f"""
        SELECT *
        FROM VW_INVOICE_SUPPLIER_CONTEXT
        WHERE INVOICE_NUMBER = '{invoice_number}'
    """)

    rows = df.collect()

    if not rows:
        return None

    return rows[0].as_dict()


# -----------------------------------------------------
# Retrieve only PRIOR invoices (true history)
# -----------------------------------------------------
def get_historical_invoices(supplier_id, current_invoice, current_invoice_date):

    df = session.sql(f"""
        SELECT *
        FROM VW_INVOICE_SUPPLIER_CONTEXT
        WHERE SUPPLIER_ID = '{supplier_id}'
        AND INVOICE_NUMBER <> '{current_invoice}'
        AND INVOICE_DATE < '{current_invoice_date}'
        ORDER BY INVOICE_DATE DESC
    """)

    rows = df.collect()

    return [r.as_dict() for r in rows]


# -----------------------------------------------------
# Rule based anomaly detection
# -----------------------------------------------------
def rule_analysis(current, historical):
    findings = []
    if not historical:
        return ["No prior invoice history available for comparison."], "Low"
    avg_amount = sum(float(r["TOTAL_AMOUNT"]) for r in historical) / len(historical)
    
    if float(current["TOTAL_AMOUNT"]) > avg_amount * 3:
        findings.append(
            f"Invoice amount {current['TOTAL_AMOUNT']} is significantly higher than historical average {round(avg_amount,2)}"
        )
    charge_types = {r["CHARGE_TYPE"] for r in historical}
    
    if current["CHARGE_TYPE"] not in charge_types:
        findings.append(
            f"Charge type '{current['CHARGE_TYPE']}' not seen in historical invoices"
        )
    
    if current["INVOICE_PHONE"] != current["SUPPLIER_PHONE"]:
        findings.append(
            "Invoice phone number does not match supplier master phone"
        )

    risk = "High" if len(findings) > 1 else "Low"
    return findings, risk


# -----------------------------------------------------
# Cortex reasoning
# -----------------------------------------------------
def cortex_reasoning(result):

    prompt = f"""
You are a finance investigation assistant.
Explain whether this invoice appears anomalous based ONLY on the prior invoice history provided.
Rules:
- Only consider earlier invoices as historical context
- If no prior invoices exist, state that the invoice cannot be historically compared

Investigation data:
{json.dumps(result, indent=2, default=str)}
Provide:
1. Short explanation of findings
2. Recommended business action
"""
    query = f"""
    SELECT SNOWFLAKE.CORTEX.COMPLETE('{MODEL_NAME}',$$ {prompt} $$) AS RESPONSE
    """
    response = session.sql(query).collect()[0]["RESPONSE"]
    return response


# -----------------------------------------------------
# Streamlit UI
# -----------------------------------------------------

st.title("🔍🤖 Agentic AI Investigation — Data Vault Example")

st.markdown(
"""
This demo shows how an **AI agent investigates invoice anomalies**
by navigating a **Data Vault model (Hubs, Links, Satellites)** stored in Snowflake.

The agent performs the following steps:

• Retrieves invoice context  
• Reviews supplier invoice history  
• Applies anomaly detection rules  
• Generates reasoning
"""
)

invoice_options = get_invoice_list()

selected_invoice = st.selectbox(
    "Select Invoice Number",
    invoice_options,
    index=0
)


if st.button("Investigate Invoice"):

    current = get_invoice_context(selected_invoice)

    if not current:
        st.error("Invoice not found")
        st.stop()

    historical = get_historical_invoices(
        current["SUPPLIER_ID"],
        selected_invoice,
        current["INVOICE_DATE"]
    )

    findings, risk = rule_analysis(current, historical)

    result = {
        "invoice": current,
        "historical": historical,
        "findings": findings,
        "risk_level": risk
    }

    reasoning = cortex_reasoning(result)

    # -------------------------------------------------
    # Display Results
    # -------------------------------------------------

    st.subheader("Investigation Summary")

    col1, col2, col3 = st.columns(3)

    col1.metric("Invoice Number", current["INVOICE_NUMBER"])
    col2.metric("Supplier", current["SUPPLIER_NAME"])
    col3.metric("Invoice Amount", f"{current['TOTAL_AMOUNT']} {current['CURRENCY']}")

    if risk == "High":
        st.error(f"🚨 Risk Level: {risk}")
    else:
        st.success(f"✅ Risk Level: {risk}")

    # -------------------------------------------------
    # Rule Findings
    # -------------------------------------------------

    st.subheader("Rule-Based Findings")

    if findings:
        for f in findings:
            st.write(f"- {f}")
    else:
        st.write("No anomalies detected")

    # -------------------------------------------------
    # AI reasoning
    # -------------------------------------------------

    st.subheader("AI Reasoning")

    st.write(reasoning)

    # -------------------------------------------------
    # Current invoice
    # -------------------------------------------------

    st.subheader("Current Invoice Context")

    st.json(current)

    # -------------------------------------------------
    # Historical invoices
    # -------------------------------------------------

    st.subheader("Prior Supplier Invoices Used for Comparison")

    if historical:
        st.dataframe(historical)
    else:
        st.info("No prior invoices available for this supplier")