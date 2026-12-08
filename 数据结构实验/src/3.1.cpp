/*
 * 实验3.1 图的邻接矩阵存储：4 种图的通用创建、输出、求度
 * 顶点 V0~V3 对应字符 A~D。运行：make run-3.1（无输入）
 */
#include <stdio.h>
#include <stdlib.h>

#define OK 1
#define ERROR 0
#define TRUE 1
#define FALSE 0
#define INFEASIBLE -1
#define OVERFLOW -2
#define INFINITY 32767              /* 表示最大值∞（带权图中无边的位置） */
#define MAX_VERTEX_NUM 20           /* 最大顶点数 */

typedef int Status;
typedef int VRType;                 /* 顶点关系类型：无权图用 0/1，带权图为权值 */
typedef char InfoType;              /* 弧相关信息类型（本实验不用） */
typedef char VertexType;            /* 顶点类型：大写字母 */

typedef enum { DG, DN, UDG, UDN } GraphKind;   /* 有向图/有向网/无向图/无向网 */

typedef struct ArcCell {
    VRType adj;                     /* 无权图：1 有边 0 无边；带权图：权值 */
    InfoType *info;                 /* 该边/弧相关信息的指针（本实验置 NULL） */
} ArcCell, AdjMatrix[MAX_VERTEX_NUM][MAX_VERTEX_NUM];

typedef struct {
    VertexType vexs[MAX_VERTEX_NUM];    /* 顶点数组 */
    AdjMatrix arcs;                     /* 邻接矩阵 */
    int vexnum, arcnum;                 /* 顶点总数与边（弧）数 */
    GraphKind kind;                     /* 图的种类标志 */
} MGraph;

/* (1) 4 种图通用的创建函数
 * arcs 实参是 int[n][3]（三元组 i,j,w），形参按一维 arcs[k*3+·] 方式访问 */
Status CreateMGraph(GraphKind GKind, MGraph &G, int vexnum, int arcnum,
                    char *vexs, int *arcs)
{
    int i, j, k, w;
    int weighted = (GKind == DN || GKind == UDN);      /* 是否带权 */
    int undirected = (GKind == UDG || GKind == UDN);   /* 是否无向 */

    G.kind = GKind;
    G.vexnum = vexnum;
    G.arcnum = arcnum;
    for (i = 0; i < vexnum; i++)
        G.vexs[i] = vexs[i];

    /* 先统一填"无边"：无权图全 0，带权图全 ∞ */
    for (i = 0; i < vexnum; i++)
        for (j = 0; j < vexnum; j++) {
            G.arcs[i][j].adj = weighted ? INFINITY : 0;
            G.arcs[i][j].info = NULL;
        }

    /* 再逐条填边（弧）：三元组依次是 i、j、w */
    for (k = 0; k < arcnum; k++) {
        i = arcs[k * 3];            /* 边的顶点 / 弧尾 */
        j = arcs[k * 3 + 1];        /* 边的另一顶点 / 弧头 */
        w = arcs[k * 3 + 2];        /* 权值（无权图恒为 1） */
        G.arcs[i][j].adj = weighted ? w : 1;
        if (undirected)             /* 无向图（网）：矩阵对称，反方向也要填 */
            G.arcs[j][i].adj = weighted ? w : 1;
    }
    return OK;
}

/* (2) 输出顶点数组和邻接矩阵：无权图 0/1，带权图权值/∞ */
Status OutMGraph(MGraph G)
{
    int i, j;
    int weighted = (G.kind == DN || G.kind == UDN);
    const char *kindName[] = { "DG 有向图", "DN 有向网", "UDG 无向图", "UDN 无向网" };

    printf("图的类型：%s\n", kindName[G.kind]);
    printf("顶点数组：");
    for (i = 0; i < G.vexnum; i++)
        printf("%c ", G.vexs[i]);
    printf("\n邻接矩阵：\n      ");
    for (i = 0; i < G.vexnum; i++)
        printf("%-4c", G.vexs[i]);
    printf("\n");
    for (i = 0; i < G.vexnum; i++) {
        printf("  %c  ", G.vexs[i]);
        for (j = 0; j < G.vexnum; j++) {
            if (weighted && G.arcs[i][j].adj == INFINITY)
                printf("∞   ");            /* 带权图：无边位置打 ∞ */
            else
                printf("%-4d", G.arcs[i][j].adj);
        }
        printf("\n");
    }
    return OK;
}

/* (3) 输出各顶点的度；有向图分出度（行统计）和入度（列统计） */
Status VerDegree(MGraph G)
{
    int i, j, outd, ind;
    int weighted = (G.kind == DN || G.kind == UDN);
    int directed = (G.kind == DG || G.kind == DN);

    for (i = 0; i < G.vexnum; i++) {
        outd = ind = 0;
        for (j = 0; j < G.vexnum; j++) {
            /* "有边"的判断两种图不同：无权看非 0，带权看非 ∞ */
            if (weighted ? (G.arcs[i][j].adj != INFINITY)
                         : (G.arcs[i][j].adj != 0))
                outd++;                 /* 第 i 行有值：出度（无向图即度） */
            if (weighted ? (G.arcs[j][i].adj != INFINITY)
                         : (G.arcs[j][i].adj != 0))
                ind++;                  /* 第 i 列有值：入度 */
        }
        if (directed)
            printf("顶点 %c：出度 = %d，入度 = %d，度 = %d\n",
                   G.vexs[i], outd, ind, outd + ind);
        else
            printf("顶点 %c：度 = %d\n", G.vexs[i], outd);
    }
    return OK;
}

/* 3. 主函数：生成题目 4 个图并逐一输出 */
int main()
{
    MGraph G1, G2, G3, G4;
    char v4[] = "ABCD";                 /* V0~V3 对应 A~D */
    char v3[] = "ABC";

    /* 三元组 (i, j, w)：无权图 w 恒为 1，二维存储、一维访问 */
    int e1[][3] = { {0,1,1}, {0,2,1}, {0,3,1}, {1,2,1}, {2,3,1} };
    int e2[][3] = { {2,0,1}, {0,1,1}, {1,0,1}, {1,2,1}, {2,1,1}, {3,1,1} };
    int e3[][3] = { {0,2,34}, {0,1,56}, {0,3,78}, {2,3,25} };
    int e4[][3] = { {0,2,50}, {2,0,64}, {1,2,45} };

    printf("========== 图1 无向图 ==========\n");
    CreateMGraph(UDG, G1, 4, 5, v4, (int *)e1);
    OutMGraph(G1);
    VerDegree(G1);

    printf("\n========== 图2 有向图 ==========\n");
    CreateMGraph(DG, G2, 4, 6, v4, (int *)e2);
    OutMGraph(G2);
    VerDegree(G2);

    printf("\n========== 图3 无向网 ==========\n");
    CreateMGraph(UDN, G3, 4, 4, v4, (int *)e3);
    OutMGraph(G3);
    VerDegree(G3);

    printf("\n========== 图4 有向网 ==========\n");
    CreateMGraph(DN, G4, 3, 3, v3, (int *)e4);
    OutMGraph(G4);
    VerDegree(G4);

    return 0;
}
