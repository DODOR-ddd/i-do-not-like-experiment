#include <stdio.h>
#include <stdlib.h>
#define OK 1
#define ERROR 0
#define TRUE 1
#define FALSE 0
#define INFEASIBLE -1
#define OVERFLOW -2
#define INFINITY 32767
#define MAX_VERTEX_NUM 20
typedef int Status;
typedef int VRType;
typedef char InfoType;
typedef char VertexType;
typedef enum { DG, DN, UDG, UDN } GraphKind;
typedef struct ArcCell {
    VRType adj;
    InfoType *info;
} ArcCell, AdjMatrix[MAX_VERTEX_NUM][MAX_VERTEX_NUM];
typedef struct {
    VertexType vexs[MAX_VERTEX_NUM];
    AdjMatrix arcs;
    int vexnum, arcnum;
    GraphKind kind;
} MGraph;
Status CreateMGraph(GraphKind GKind, MGraph &G, int vexnum, int arcnum,
                    char *vexs, int *arcs)
{
    int i, j, k, w;
    int weighted = (GKind == DN || GKind == UDN);
    int undirected = (GKind == UDG || GKind == UDN);
    G.kind = GKind;
    G.vexnum = vexnum;
    G.arcnum = arcnum;
    for (i = 0; i < vexnum; i++)
        G.vexs[i] = vexs[i];
    for (i = 0; i < vexnum; i++)
        for (j = 0; j < vexnum; j++) {
            G.arcs[i][j].adj = weighted ? INFINITY : 0;
            G.arcs[i][j].info = NULL;
        }
    for (k = 0; k < arcnum; k++) {
        i = arcs[k * 3];
        j = arcs[k * 3 + 1];
        w = arcs[k * 3 + 2];
        G.arcs[i][j].adj = weighted ? w : 1;
        if (undirected)
            G.arcs[j][i].adj = weighted ? w : 1;
    }
    return OK;
}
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
                printf("∞   ");
            else
                printf("%-4d", G.arcs[i][j].adj);
        }
        printf("\n");
    }
    return OK;
}
Status VerDegree(MGraph G)
{
    int i, j, outd, ind;
    int weighted = (G.kind == DN || G.kind == UDN);
    int directed = (G.kind == DG || G.kind == DN);
    for (i = 0; i < G.vexnum; i++) {
        outd = ind = 0;
        for (j = 0; j < G.vexnum; j++) {
            if (weighted ? (G.arcs[i][j].adj != INFINITY)
                         : (G.arcs[i][j].adj != 0))
                outd++;
            if (weighted ? (G.arcs[j][i].adj != INFINITY)
                         : (G.arcs[j][i].adj != 0))
                ind++;
        }
        if (directed)
            printf("顶点 %c：出度 = %d，入度 = %d，度 = %d\n",
                   G.vexs[i], outd, ind, outd + ind);
        else
            printf("顶点 %c：度 = %d\n", G.vexs[i], outd);
    }
    return OK;
}
int main()
{
    MGraph G1, G2, G3, G4;
    char v4[] = "ABCD";
    char v3[] = "ABC";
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
