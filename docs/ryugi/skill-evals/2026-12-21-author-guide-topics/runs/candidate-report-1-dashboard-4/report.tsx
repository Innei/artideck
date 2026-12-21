import { LineChart, Panel, Report, Stat, Table } from '@ryugi/report';
import queue from './data/queue.json';
import slowJobs from './data/slow-jobs.json';

export default function JobQueue() {
  return (
    <Report title="Job queue" caption="Simulated data" layout="dashboard">
      <Panel span={8} rows={6}>
        <LineChart
          id="depth-history"
          source="queue"
          title="Queue depth"
          subtitle="Jobs waiting, last 30 minutes (simulated)"
          data={queue.history}
          x="minute"
          series={[{ key: 'depth', label: 'Jobs waiting' }]}
        />
      </Panel>
      <Panel span={4} rows={1}>
        <Stat id="depth" source="queue" title="Jobs waiting" value={queue.depth} />
      </Panel>
      <Panel span={4} rows={1}>
        <Stat id="per-minute" source="queue" title="Jobs per minute" value={queue.perMinute} />
      </Panel>
      <Panel span={4} rows={4}>
        <Table
          id="slowest-jobs"
          source="slow-jobs"
          title="Five slowest jobs (simulated)"
          rows={slowJobs}
          rowKey="id"
          columns={[
            { key: 'id', label: 'ID' },
            { key: 'name', label: 'Name' },
            { key: 'seconds', label: 'Seconds', align: 'right' },
          ]}
        />
      </Panel>
    </Report>
  );
}
