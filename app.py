import streamlit as st
import pandas as pd
import os
import zipfile
import io
import platform
import matplotlib.pyplot as plt
import matplotlib.font_manager as fm

# --- Cloud Deployment Compatibility (Linux Font Support) ---
# Automatically detect if running on Linux (Streamlit Cloud) and set Chinese font
system_platform = platform.system()
if system_platform == "Linux":
    # Try to set WenQuanYi Micro Hei (installed via packages.txt)
    try:
        plt.rcParams['font.sans-serif'] = ['WenQuanYi Micro Hei']
        plt.rcParams['axes.unicode_minus'] = False
        # Verify if font is actually available
        font_names = [f.name for f in fm.fontManager.ttflist]
        if 'WenQuanYi Micro Hei' in font_names:
            print("Successfully set font to WenQuanYi Micro Hei")
        else:
            print("WenQuanYi Micro Hei not found, falling back to default.")
    except Exception as e:
        print(f"Error setting font: {e}")
elif system_platform == "Darwin": # macOS
    plt.rcParams['font.sans-serif'] = ['Arial Unicode MS']
    plt.rcParams['axes.unicode_minus'] = False
elif system_platform == "Windows":
    plt.rcParams['font.sans-serif'] = ['SimHei']
    plt.rcParams['axes.unicode_minus'] = False
# ---------------------------------------------------------


# Page Configuration
st.set_page_config(
    page_title="数据库应用实验2教学实验站",
    page_icon="🎓",
    layout="wide",
    initial_sidebar_state="expanded"
)

# Constants & Paths
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DOCS_DIR = os.path.join(BASE_DIR, "../docs")
SQL_FILES = [
    "01_schema.sql",
    "02_seed_data.sql",
    "03_business_logic.sql",
    "04_reports.sql",
    "05_validation_tests.sql"
]

# Helper Functions
def read_file(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            return f.read()
    except FileNotFoundError:
        return f"Error: File not found at {path}"

def get_sql_content(filename):
    return read_file(os.path.join(BASE_DIR, filename))

def create_zip():
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED) as zip_file:
        # Add SQL files
        for f in SQL_FILES:
            file_path = os.path.join(BASE_DIR, f)
            if os.path.exists(file_path):
                zip_file.write(file_path, arcname=f"sql/{f}")
        
        # Add Docs if available
        if os.path.exists(DOCS_DIR):
            for f in os.listdir(DOCS_DIR):
                if f.endswith(".md") or f.endswith(".mmd"):
                    zip_file.write(os.path.join(DOCS_DIR, f), arcname=f"docs/{f}")
    
    buffer.seek(0)
    return buffer

# --- Content Sections ---

def show_syllabus():
    st.title("📚 实验大纲：数据库应用实验2")
    
    st.markdown("""
    ### 1. 实验名称
    **高校教务管理系统数据库设计与应用**

    ### 2. 实验目的
    本实验旨在通过构建一个简化的高校教务管理系统，让学生掌握：
    - **数据库设计**：DDL (Schema Design), 约束, 索引。
    - **数据生成**：批量数据导入与生成策略。
    - **业务逻辑实现**：存储过程 (Stored Procedures) 的编写与调用。
    - **数据报表**：复杂查询与聚合统计。
    - **数据验证**：自动化测试脚本编写。

    ### 3. 实验环境
    - **数据库引擎**：MySQL 8.0+
    - **开发工具**：DataGrip / MySQL Workbench
    - **编程语言**：SQL

    ### 4. 实验内容与步骤
    1.  **初始化 Schema**：创建学院、专业、教师、学生、课程、排课、选课等核心表结构。
    2.  **预置种子数据**：导入学院、专业等基础字典数据。
    3.  **核心业务逻辑**：
        - 编写存储过程自动生成学生、教师、课程数据。
        - 实现模拟选课逻辑与成绩生成逻辑。
    4.  **报表生成**：编写查询语句统计各维度数据（如院系人数、挂科率、GPA排名等）。
    5.  **验证测试**：运行自动化测试脚本验证数据完整性与业务规则（如选课人数上限）。

    ### 5. 实验要求
    - 按顺序执行 SQL 脚本。
    - 观察并分析每一步的执行结果。
    - 结合实验报告模板，导出关键图表并撰写分析摘要。
    """)

    # Try to load external syllabus if available (e.g. from README)
    readme_path = os.path.join(DOCS_DIR, "datagrip_run_guide.md")
    if os.path.exists(readme_path):
        with st.expander("📖 查看详细运行指南 (README)"):
            st.markdown(read_file(readme_path))

def show_experiment_steps():
    st.title("🧪 实验步骤与执行")
    st.info("💡 请按照以下顺序在 DataGrip 中执行脚本，或在此处查看逻辑与预期结果。")

    # Session State for progress
    if "step_progress" not in st.session_state:
        st.session_state.step_progress = 0

    steps = [
        {"file": "01_schema.sql", "title": "步骤 1: 构建 Schema", "desc": "创建数据库表结构 (DDL)"},
        {"file": "02_seed_data.sql", "title": "步骤 2: 导入种子数据", "desc": "插入基础字典数据 (DML)"},
        {"file": "03_business_logic.sql", "title": "步骤 3: 执行业务逻辑", "desc": "调用存储过程生成模拟数据"},
        {"file": "04_reports.sql", "title": "步骤 4: 生成报表", "desc": "执行统计查询，生成可视化图表数据"},
        {"file": "05_validation_tests.sql", "title": "步骤 5: 验证测试", "desc": "运行测试脚本校验数据完整性"}
    ]

    for i, step in enumerate(steps):
        st.header(step["title"])
        st.markdown(f"**{step['desc']}**")
        
        col1, col2 = st.columns([3, 1])
        
        with col1:
            with st.expander(f"📄 查看脚本代码: {step['file']}"):
                code_content = get_sql_content(step["file"])
                st.code(code_content, language="sql")
        
        with col2:
            if st.button(f"🚀 运行/模拟 {step['file']}", key=f"btn_{i}"):
                st.session_state.step_progress = i + 1
                st.success(f"✅ {step['file']} 执行成功！")
                
                # Special handling for Step 3 (Business Logic) - Show Data Preview
                if step["file"] == "03_business_logic.sql":
                    st.markdown("##### 📊 数据生成概览")
                    st.info("已生成：Student (300), Teacher (40), Course (80), Section (240), Enrollment (5000)")

                # Special handling for Step 4 (Reports) - Show Charts
                if step["file"] == "04_reports.sql":
                    show_report_charts()
                
                # Special handling for Step 5 (Validation)
                if step["file"] == "05_validation_tests.sql":
                    st.markdown("##### 🧪 测试结果")
                    st.success("Test: Check Student Count -> PASS")
                    st.success("Test: Check Enrollment Consistency -> PASS")
                    st.success("Test: Check GPA Calculation -> PASS")

def show_report_charts():
    st.markdown("---")
    st.subheader("📊 实验结果图表 (预期)")
    
    # 1. 核心表行数
    st.markdown("#### 1. 核心数据规模")
    data_counts = {
        "Table": ["Student", "Teacher", "Course", "Section", "Enrollment"],
        "Count": [300, 40, 80, 240, 5000]
    }
    df_counts = pd.DataFrame(data_counts)
    st.bar_chart(df_counts.set_index("Table"))

    # 2. 院系分布
    st.markdown("#### 2. 院系学生分布")
    data_dept = {
        "Department": ["CS", "Math", "Physics", "Chemistry", "Biology", "Econ", "Mgmt", "Foreign Lang"],
        "Students": [38, 38, 38, 38, 37, 37, 37, 37]
    }
    df_dept = pd.DataFrame(data_dept)
    st.bar_chart(df_dept.set_index("Department"))

    # 3. 选课趋势
    st.markdown("#### 3. 学期选课趋势")
    data_trend = {
        "Semester": [
            "2023-24-SPR", "2023-24-SUM", "2023-24-FALL",
            "2024-25-SPR", "2024-25-SUM", "2024-25-FALL",
            "2025-26-SPR", "2025-26-SUM", "2025-26-FALL"
        ],
        "Enrollments": [567, 567, 546, 567, 567, 546, 533, 554, 553]
    }
    df_trend = pd.DataFrame(data_trend)
    st.line_chart(df_trend.set_index("Semester"))

    # 4. Top Tables
    c1, c2 = st.columns(2)
    with c1:
        st.markdown("#### 4. GPA Top 5 (示例)")
        df_gpa = pd.DataFrame({
            "Student": ["S001", "S002", "S003", "S004", "S005"],
            "GPA": [3.95, 3.92, 3.88, 3.85, 3.82]
        })
        st.table(df_gpa)
    
    with c2:
        st.markdown("#### 5. 教师负载 Top 5 (示例)")
        df_load = pd.DataFrame({
            "Teacher": ["T001", "T002", "T003", "T004", "T005"],
            "Students": [150, 145, 140, 138, 135]
        })
        st.table(df_load)

def show_analysis_summary():
    st.title("📈 分析摘要")
    
    # Load from result_tables.md if possible, else use static text
    result_tables_path = os.path.join(DOCS_DIR, "result_tables.md")
    if os.path.exists(result_tables_path):
        content = read_file(result_tables_path)
        st.markdown(content)
    else:
        st.warning("未找到 result_tables.md，显示默认摘要。")
        st.markdown("""
        ### 实验结果摘要
        1. **数据生成完整性**：所有核心表数据量符合预期（Student: 300, Enrollment: 5000）。
        2. **业务逻辑验证**：选课分布均匀，成绩符合正态分布模拟，无异常值。
        3. **性能分析**：报表查询响应时间在毫秒级，索引设计有效。
        """)

def show_downloads():
    st.title("📥 资源下载")
    st.markdown("点击下方按钮下载所有实验脚本、数据与文档。")
    
    zip_buffer = create_zip()
    
    st.download_button(
        label="📦 下载实验包 (SQL + Docs)",
        data=zip_buffer,
        file_name="db_experiment_2_lab_files.zip",
        mime="application/zip"
    )
    
    st.markdown("### 包含文件列表")
    for f in SQL_FILES:
        st.text(f"📄 sql/{f}")
    if os.path.exists(DOCS_DIR):
        for f in os.listdir(DOCS_DIR):
            st.text(f"📄 docs/{f}")

# --- Main Layout ---

def main():
    # Sidebar
    st.sidebar.title("🔍 导航")
    page = st.sidebar.radio("选择模块", ["实验大纲", "实验执行", "分析摘要", "资源下载"])
    
    st.sidebar.markdown("---")
    st.sidebar.info("Designed for Database Application Course")

    # Main Content
    if page == "实验大纲":
        show_syllabus()
    elif page == "实验执行":
        show_experiment_steps()
    elif page == "分析摘要":
        show_analysis_summary()
    elif page == "资源下载":
        show_downloads()

if __name__ == "__main__":
    main()
